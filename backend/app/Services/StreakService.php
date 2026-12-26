<?php

namespace App\Services;

use App\Events\GoalReached;
use App\Events\StreakMilestoneReached;
use App\Models\DailyStep;
use App\Models\Streak;
use App\Models\StreakDay;
use App\Models\StreakFreeze;
use App\Models\User;
use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

/**
 * Core streak engine handling:
 *  - Idempotent end-of-day finalization (met / frozen / missed)
 *  - Freeze earning every 7 consecutive streak days (capped at 2 unused)
 *  - Provisional today goal completion on StepsSynced (firing GoalReached and
 *    StreakMilestoneReached at 7, 30, 100, 200, 365 once per day)
 *  - Safe backfill re-evaluation (including freeze refund when a frozen day is backfilled)
 */
class StreakService
{
    public const FREEZE_INTERVAL_DAYS = 7;
    public const MAX_UNUSED_FREEZES = 2;
    public const OVERVIEW_CACHE_TTL_SECONDS = 60;

    /**
     * @var list<int>
     */
    public const MILESTONES = [7, 30, 100, 200, 365];

    /**
     * Finalize a single local calendar date for a user.
     * Strictly idempotent: calling processDay twice for the same user/date
     * never double-increments current, never consumes two freezes, and never
     * fires duplicate events.
     */
    public function processDay(User $user, string|CarbonImmutable $date): Streak
    {
        $dateStr = $this->normalizeDate($date, $user);
        $events = [];

        /** @var Streak $result */
        $result = DB::transaction(function () use ($user, $dateStr, &$events): Streak {
            $streak = $this->lockOrCreateStreak($user);

            /** @var StreakDay|null $existingDay */
            $existingDay = StreakDay::query()
                ->where('user_id', $user->id)
                ->where('date', $dateStr)
                ->lockForUpdate()
                ->first();

            // Already finalized -> idempotent no-op.
            if ($existingDay !== null && ! $existingDay->is_provisional) {
                return $streak->fresh();
            }

            $steps = $this->stepsForDate($user, $dateStr);
            $goal = $this->dailyGoalFor($user);

            // If today was provisionally marked met earlier, finalize without double-counting.
            if ($existingDay !== null && $existingDay->is_provisional && $existingDay->status === StreakDay::STATUS_MET) {
                if ($steps >= $goal) {
                    $existingDay->update(['is_provisional' => false]);
                    $this->advanceLastProcessedDate($streak, $dateStr);

                    return $streak->fresh();
                }

                // Steps were corrected downward below goal -> recalculate cleanly.
                $existingDay->delete();
                return $this->finalizeDayWithinTransaction($user, $streak, $dateStr, $steps, $goal, $events);
            }

            return $this->finalizeDayWithinTransaction($user, $streak, $dateStr, $steps, $goal, $events);
        });

        $this->dispatchQueuedEvents($events);
        $this->forgetOverviewCache($user);

        return $result;
    }

    /**
     * Invoked on StepsSynced:
     *  - For the user's local today: provisionally marks today as met once goal is reached.
     *  - For a past backfilled date: safely re-evaluates the streak from that date forward.
     */
    public function handleStepsSynced(User $user, string $date, int $steps): Streak
    {
        $localToday = UserLocalDate::forUser($user);

        if ($date === $localToday) {
            return $this->markTodayProvisionalIfMet($user, $date, $steps);
        }

        if ($date < $localToday) {
            return $this->recalculateFromDate($user, $date);
        }

        return $this->lockOrCreateStreak($user);
    }

    /**
     * Provisionally marks today as `met` when the user crosses their daily goal,
     * firing GoalReached once per day and StreakMilestoneReached at milestones.
     */
    public function markTodayProvisionalIfMet(User $user, string $dateStr, int $steps): Streak
    {
        $goal = $this->dailyGoalFor($user);
        $events = [];

        /** @var Streak $result */
        $result = DB::transaction(function () use ($user, $dateStr, $steps, $goal, &$events): Streak {
            $streak = $this->lockOrCreateStreak($user);

            /** @var StreakDay|null $existingDay */
            $existingDay = StreakDay::query()
                ->where('user_id', $user->id)
                ->where('date', $dateStr)
                ->lockForUpdate()
                ->first();

            if ($steps < $goal) {
                // If an explicit correction lowered today's steps below goal after a provisional met,
                // undo the provisional row and re-sync streak from prior finalized days.
                if ($existingDay !== null && $existingDay->is_provisional) {
                    $existingDay->delete();
                    $this->rebuildStreakFromDays($user, $streak);
                }

                return $streak->fresh();
            }

            // Already marked met for today (provisional or finalized) -> no duplicate increment/events.
            if ($existingDay !== null && $existingDay->status === StreakDay::STATUS_MET) {
                return $streak->fresh();
            }

            $newCurrent = $this->computeNextCurrent($streak, $dateStr);

            StreakDay::updateOrCreate(
                ['user_id' => $user->id, 'date' => $dateStr],
                [
                    'status' => StreakDay::STATUS_MET,
                    'is_provisional' => true,
                ],
            );

            $streak->update([
                'current' => $newCurrent,
                'longest' => max($streak->longest, $newCurrent),
                'last_goal_date' => $dateStr,
            ]);

            $this->maybeAwardFreeze($user, $newCurrent);

            $events[] = new GoalReached($user, $dateStr, $steps, $goal, $newCurrent);
            if (in_array($newCurrent, self::MILESTONES, true)) {
                $events[] = new StreakMilestoneReached($user, $newCurrent, $dateStr);
            }

            return $streak->fresh();
        });

        $this->dispatchQueuedEvents($events);

        return $result;
    }

    /**
     * Safely re-evaluates a backfilled past date and all subsequent recorded
     * dates so missed/frozen days can recover cleanly without double-counting.
     */
    public function recalculateFromDate(User $user, string $fromDate): Streak
    {
        $localToday = UserLocalDate::forUser($user);
        $goal = $this->dailyGoalFor($user);
        $events = [];

        /** @var Streak $result */
        $result = DB::transaction(function () use ($user, $fromDate, $localToday, $goal, &$events): Streak {
            $streak = $this->lockOrCreateStreak($user);

            // Determine the end date to replay through: either last_processed_date or
            // today if today already has a provisional row (or at least $fromDate).
            $latestExistingDay = StreakDay::query()
                ->where('user_id', $user->id)
                ->max('date');

            $endDate = $fromDate;
            if ($latestExistingDay !== null && (string) $latestExistingDay > $endDate) {
                $endDate = CarbonImmutable::parse((string) $latestExistingDay)->toDateString();
            }
            if ($streak->last_processed_date !== null && $streak->last_processed_date->toDateString() > $endDate) {
                $endDate = $streak->last_processed_date->toDateString();
            }

            // Don't finalize localToday if it hasn't been provisionally met yet.
            $yesterday = CarbonImmutable::parse($localToday)->subDay()->toDateString();
            $todayDay = StreakDay::query()
                ->where('user_id', $user->id)
                ->where('date', $localToday)
                ->first();
            $includeToday = $todayDay !== null;
            $replayEnd = $includeToday ? $localToday : min($endDate, $yesterday);

            if ($replayEnd < $fromDate) {
                return $streak->fresh();
            }

            // Refund any freezes consumed on dates >= $fromDate so replay decides cleanly.
            StreakFreeze::query()
                ->where('user_id', $user->id)
                ->whereNotNull('used_on')
                ->where('used_on', '>=', $fromDate)
                ->update(['used_on' => null]);

            // Preserve which dates already had 'met' status before replay so we never re-fire GoalReached.
            $previouslyMetDates = StreakDay::query()
                ->where('user_id', $user->id)
                ->where('date', '>=', $fromDate)
                ->where('status', StreakDay::STATUS_MET)
                ->pluck('date')
                ->map(fn ($d) => CarbonImmutable::parse((string) $d)->toDateString())
                ->flip()
                ->all();

            // Fetch all daily_steps in the replay window in a single query.
            $stepsByDate = DailyStep::query()
                ->where('user_id', $user->id)
                ->whereBetween('date', [$fromDate, $replayEnd])
                ->pluck('steps', 'date')
                ->mapWithKeys(fn ($steps, $date) => [
                    CarbonImmutable::parse((string) $date)->toDateString() => (int) $steps,
                ])
                ->all();

            // Establish baseline streak immediately before $fromDate.
            [$runningCurrent, $runningLastGoalDate] = $this->baselineBefore($user, $fromDate);
            $runningLongest = $streak->longest;

            $cursor = CarbonImmutable::parse($fromDate)->startOfDay();
            $endCursor = CarbonImmutable::parse($replayEnd)->startOfDay();

            while ($cursor->lte($endCursor)) {
                $d = $cursor->toDateString();
                $isProvisional = ($d === $localToday);
                $steps = $stepsByDate[$d] ?? 0;

                if ($steps >= $goal) {
                    $prevCalendarDay = $cursor->subDay()->toDateString();
                    $runningCurrent = ($runningLastGoalDate === $prevCalendarDay)
                        ? $runningCurrent + 1
                        : 1;
                    $runningLastGoalDate = $d;
                    $runningLongest = max($runningLongest, $runningCurrent);

                    StreakDay::updateOrCreate(
                        ['user_id' => $user->id, 'date' => $d],
                        [
                            'status' => StreakDay::STATUS_MET,
                            'is_provisional' => $isProvisional,
                        ],
                    );

                    $this->maybeAwardFreeze($user, $runningCurrent);

                    if (! isset($previouslyMetDates[$d])) {
                        $events[] = new GoalReached($user, $d, $steps, $goal, $runningCurrent);
                        if (in_array($runningCurrent, self::MILESTONES, true)) {
                            $events[] = new StreakMilestoneReached($user, $runningCurrent, $d);
                        }
                    }
                } elseif (! $isProvisional) {
                    $freeze = null;
                    if ($runningCurrent > 0) {
                        $freeze = StreakFreeze::query()
                            ->where('user_id', $user->id)
                            ->whereNull('used_on')
                            ->oldest('earned_at')
                            ->lockForUpdate()
                            ->first();
                    }

                    if ($freeze !== null) {
                        $freeze->update(['used_on' => $d]);
                        $runningLastGoalDate = $d;

                        StreakDay::updateOrCreate(
                            ['user_id' => $user->id, 'date' => $d],
                            [
                                'status' => StreakDay::STATUS_FROZEN,
                                'is_provisional' => false,
                            ],
                        );
                    } else {
                        $runningCurrent = 0;

                        StreakDay::updateOrCreate(
                            ['user_id' => $user->id, 'date' => $d],
                            [
                                'status' => StreakDay::STATUS_MISSED,
                                'is_provisional' => false,
                            ],
                        );
                    }
                }

                $cursor = $cursor->addDay();
            }

            $finalProcessed = $includeToday ? $yesterday : $replayEnd;
            $existingProcessed = $streak->last_processed_date?->toDateString();
            $nextProcessed = ($existingProcessed !== null && $existingProcessed > $finalProcessed)
                ? $existingProcessed
                : $finalProcessed;

            $streak->update([
                'current' => $runningCurrent,
                'longest' => max($runningLongest, $runningCurrent),
                'last_goal_date' => $runningLastGoalDate,
                'last_processed_date' => $nextProcessed,
            ]);

            return $streak->fresh();
        });

        $this->dispatchQueuedEvents($events);

        return $result;
    }

    public function forgetOverviewCache(User $user): void
    {
        $versionKey = "streak:overview:ver:{$user->id}";
        $next = ((int) Cache::get($versionKey, 1)) + 1;
        Cache::put($versionKey, $next, now()->addDays(7));
    }

    public function overviewCacheKey(User $user, string $yearMonth): string
    {
        $version = (int) Cache::get("streak:overview:ver:{$user->id}", 1);

        return "streak:overview:user:{$user->id}:v{$version}:{$yearMonth}";
    }

    /**
     * Build and cache (60s in Redis, version-invalidated on StepsSynced) the full
     * `/api/v1/streak` payload for a given YYYY-MM calendar month.
     *
     * @return array<string, mixed>
     */
    public function getStreakOverview(User $user, string $yearMonth): array
    {
        return Cache::remember(
            $this->overviewCacheKey($user, $yearMonth),
            self::OVERVIEW_CACHE_TTL_SECONDS,
            fn (): array => $this->buildStreakOverview($user, $yearMonth),
        );
    }

    /**
     * @return array<string, mixed>
     */
    private function buildStreakOverview(User $user, string $yearMonth): array
    {
        $streak = $user->streak()->first();
        $current = $streak?->current ?? 0;
        $longest = $streak?->longest ?? 0;

        $totalSteps = (int) DailyStep::query()
            ->where('user_id', $user->id)
            ->sum('steps');

        $freezes = StreakFreeze::query()
            ->where('user_id', $user->id)
            ->orderByDesc('earned_at')
            ->get();

        $freezesAvailable = $freezes->whereNull('used_on')->count();

        $monthStart = CarbonImmutable::createFromFormat('!Y-m', $yearMonth)->startOfMonth();
        $monthEnd = $monthStart->endOfMonth()->startOfDay();

        $daysByDate = StreakDay::query()
            ->where('user_id', $user->id)
            ->whereBetween('date', [$monthStart->toDateString(), $monthEnd->toDateString()])
            ->get()
            ->keyBy(fn (StreakDay $day): string => $day->date->toDateString());

        $history = [];
        for ($c = $monthStart; $c->lte($monthEnd); $c = $c->addDay()) {
            $d = $c->toDateString();
            /** @var StreakDay|null $day */
            $day = $daysByDate->get($d);
            $history[] = [
                'date' => $d,
                'status' => $day?->status,
                'is_provisional' => (bool) ($day?->is_provisional ?? false),
            ];
        }

        return [
            'current' => $current,
            'longest' => $longest,
            'last_goal_date' => $streak?->last_goal_date?->toDateString(),
            'last_processed_date' => $streak?->last_processed_date?->toDateString(),
            'total_steps' => $totalSteps,
            'freezes_available' => $freezesAvailable,
            'next_milestone' => $this->nextMilestonePayload($current),
            'month' => $yearMonth,
            'history' => $history,
            'freeze_history' => $freezes->map(fn (StreakFreeze $freeze): array => [
                'id' => $freeze->id,
                'earned_at' => UserLocalDate::toIso8601Utc($freeze->earned_at),
                'used_on' => $freeze->used_on?->toDateString(),
                'earned_for_streak' => $freeze->earned_for_streak,
            ])->values()->all(),
        ];
    }

    /**
     * Compute next milestone target and progress percentage for the current streak.
     *
     * @return array{target: int, current: int, remaining: int, progress_percent: float}
     */
    public function nextMilestonePayload(int $current): array
    {
        $target = null;
        $previousMilestone = 0;

        foreach (self::MILESTONES as $milestone) {
            if ($current < $milestone) {
                $target = $milestone;
                break;
            }
            $previousMilestone = $milestone;
        }

        // Beyond 365 days, advance in 100-day increments (400, 500, ...).
        if ($target === null) {
            $target = (int) (floor($current / 100) + 1) * 100;
            $previousMilestone = $target - 100;
        }

        $span = max(1, $target - $previousMilestone);
        $progress = round((($current - $previousMilestone) / $span) * 100, 1);

        return [
            'target' => $target,
            'current' => $current,
            'remaining' => max(0, $target - $current),
            'progress_percent' => min(100.0, max(0.0, $progress)),
        ];
    }

    /**
     * @param  list<object>  $events
     */
    private function finalizeDayWithinTransaction(
        User $user,
        Streak $streak,
        string $dateStr,
        int $steps,
        int $goal,
        array &$events,
    ): Streak {
        if ($steps >= $goal) {
            $newCurrent = $this->computeNextCurrent($streak, $dateStr);

            StreakDay::updateOrCreate(
                ['user_id' => $user->id, 'date' => $dateStr],
                [
                    'status' => StreakDay::STATUS_MET,
                    'is_provisional' => false,
                ],
            );

            $streak->update([
                'current' => $newCurrent,
                'longest' => max($streak->longest, $newCurrent),
                'last_goal_date' => $dateStr,
                'last_processed_date' => $this->laterDate($streak->last_processed_date?->toDateString(), $dateStr),
            ]);

            $this->maybeAwardFreeze($user, $newCurrent);

            $events[] = new GoalReached($user, $dateStr, $steps, $goal, $newCurrent);
            if (in_array($newCurrent, self::MILESTONES, true)) {
                $events[] = new StreakMilestoneReached($user, $newCurrent, $dateStr);
            }

            return $streak->fresh();
        }

        // Goal was NOT met: check if an unused freeze can preserve an active streak.
        $alreadyUsedToday = StreakFreeze::query()
            ->where('user_id', $user->id)
            ->where('used_on', $dateStr)
            ->exists();

        if ($alreadyUsedToday) {
            StreakDay::updateOrCreate(
                ['user_id' => $user->id, 'date' => $dateStr],
                [
                    'status' => StreakDay::STATUS_FROZEN,
                    'is_provisional' => false,
                ],
            );
            $this->advanceLastProcessedDate($streak, $dateStr);

            return $streak->fresh();
        }

        $freeze = null;
        if ($streak->current > 0) {
            $freeze = StreakFreeze::query()
                ->where('user_id', $user->id)
                ->whereNull('used_on')
                ->oldest('earned_at')
                ->lockForUpdate()
                ->first();
        }

        if ($freeze !== null) {
            $freeze->update(['used_on' => $dateStr]);

            StreakDay::updateOrCreate(
                ['user_id' => $user->id, 'date' => $dateStr],
                [
                    'status' => StreakDay::STATUS_FROZEN,
                    'is_provisional' => false,
                ],
            );

            $streak->update([
                'current' => $streak->current,
                'longest' => $streak->longest,
                'last_goal_date' => $dateStr,
                'last_processed_date' => $this->laterDate($streak->last_processed_date?->toDateString(), $dateStr),
            ]);
        } else {
            StreakDay::updateOrCreate(
                ['user_id' => $user->id, 'date' => $dateStr],
                [
                    'status' => StreakDay::STATUS_MISSED,
                    'is_provisional' => false,
                ],
            );

            $streak->update([
                'current' => 0,
                'longest' => $streak->longest,
                'last_processed_date' => $this->laterDate($streak->last_processed_date?->toDateString(), $dateStr),
            ]);
        }

        return $streak->fresh();
    }

    private function lockOrCreateStreak(User $user): Streak
    {
        $streak = Streak::query()->where('user_id', $user->id)->lockForUpdate()->first();
        if ($streak !== null) {
            return $streak;
        }

        return Streak::create([
            'user_id' => $user->id,
            'current' => 0,
            'longest' => 0,
            'last_goal_date' => null,
            'last_processed_date' => null,
        ]);
    }

    private function computeNextCurrent(Streak $streak, string $dateStr): int
    {
        if ($streak->last_goal_date === null) {
            return 1;
        }

        // Pure calendar-date subtraction so DST transitions never break consecutiveness.
        $previousCalendarDay = CarbonImmutable::createFromFormat('!Y-m-d', $dateStr)
            ->subDay()
            ->toDateString();

        return $streak->last_goal_date->toDateString() === $previousCalendarDay
            ? $streak->current + 1
            : 1;
    }

    private function maybeAwardFreeze(User $user, int $currentStreak): void
    {
        if ($currentStreak <= 0 || $currentStreak % self::FREEZE_INTERVAL_DAYS !== 0) {
            return;
        }

        $unusedCount = StreakFreeze::query()
            ->where('user_id', $user->id)
            ->whereNull('used_on')
            ->count();

        if ($unusedCount >= self::MAX_UNUSED_FREEZES) {
            return;
        }

        // Avoid duplicating a freeze already awarded for this exact streak length today.
        $alreadyEarnedRecently = StreakFreeze::query()
            ->where('user_id', $user->id)
            ->where('earned_for_streak', $currentStreak)
            ->where('earned_at', '>=', now()->utc()->subHours(24))
            ->exists();

        if ($alreadyEarnedRecently) {
            return;
        }

        StreakFreeze::create([
            'user_id' => $user->id,
            'earned_at' => now()->utc(),
            'earned_for_streak' => $currentStreak,
        ]);
    }

    /**
     * Reconstruct the active streak count and last_goal_date immediately prior to $beforeDate.
     *
     * @return array{0: int, 1: ?string}
     */
    private function baselineBefore(User $user, string $beforeDate): array
    {
        $days = StreakDay::query()
            ->where('user_id', $user->id)
            ->where('date', '<', $beforeDate)
            ->orderByDesc('date')
            ->get();

        if ($days->isEmpty()) {
            return [0, null];
        }

        $expected = CarbonImmutable::createFromFormat('!Y-m-d', $beforeDate)->subDay();
        $count = 0;
        $lastGoalDate = null;

        foreach ($days as $day) {
            $d = $day->date->toDateString();
            if ($d !== $expected->toDateString()) {
                break;
            }
            if ($day->status === StreakDay::STATUS_MISSED) {
                break;
            }
            $lastGoalDate ??= $d;
            if ($day->status === StreakDay::STATUS_MET) {
                $count++;
            }
            $expected = $expected->subDay();
        }

        return [$count, $lastGoalDate];
    }

    private function rebuildStreakFromDays(User $user, Streak $streak): void
    {
        $latest = StreakDay::query()
            ->where('user_id', $user->id)
            ->orderByDesc('date')
            ->first();

        if ($latest === null) {
            $streak->update(['current' => 0, 'last_goal_date' => null]);
            return;
        }

        $nextDay = $latest->date->addDay()->toDateString();
        [$count, $lastGoalDate] = $this->baselineBefore($user, $nextDay);
        $streak->update([
            'current' => $count,
            'last_goal_date' => $lastGoalDate,
        ]);
    }

    private function advanceLastProcessedDate(Streak $streak, string $dateStr): void
    {
        $next = $this->laterDate($streak->last_processed_date?->toDateString(), $dateStr);
        if ($next !== $streak->last_processed_date?->toDateString()) {
            $streak->update(['last_processed_date' => $next]);
        }
    }

    private function laterDate(?string $a, string $b): string
    {
        if ($a === null || $b > $a) {
            return $b;
        }

        return $a;
    }

    private function stepsForDate(User $user, string $dateStr): int
    {
        return (int) (DailyStep::query()
            ->where('user_id', $user->id)
            ->where('date', $dateStr)
            ->value('steps') ?? 0);
    }

    private function dailyGoalFor(User $user): int
    {
        return (int) ($user->daily_goal ?: $user->daily_step_goal ?: 8000);
    }

    private function normalizeDate(string|CarbonImmutable $date, User $user): string
    {
        if ($date instanceof CarbonImmutable) {
            return $date->toDateString();
        }

        return CarbonImmutable::parse($date, $user->timezone ?: 'UTC')->toDateString();
    }

    /**
     * @param  list<object>  $events
     */
    private function dispatchQueuedEvents(array $events): void
    {
        foreach ($events as $evt) {
            event($evt);
        }
    }
}
