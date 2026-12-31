<?php

namespace App\Services;

use App\Models\DailyStep;
use App\Models\StreakDay;
use App\Models\StreakFreeze;
use App\Models\User;
use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Cache;

/**
 * Builds and caches (30s per user) the aggregated Home screen payload.
 * Invalidated automatically when StepsSynced fires.
 */
class HomeSummaryService
{
    public const CACHE_TTL_SECONDS = 30;
    public const EVENING_RISK_HOUR = 18;

    public function __construct(
        private readonly StepService $stepService,
        private readonly ChallengeService $challengeService,
        private readonly CheerService $cheerService,
    ) {}

    public function cacheKey(User $user): string
    {
        return "home:summary:user:{$user->id}";
    }

    public function forget(User $user): void
    {
        Cache::forget($this->cacheKey($user));
    }

    /**
     * @return array<string, mixed>
     */
    public function getSummary(User $user): array
    {
        return Cache::remember(
            $this->cacheKey($user),
            self::CACHE_TTL_SECONDS,
            fn (): array => $this->buildSummary($user),
        );
    }

    /**
     * @return array<string, mixed>
     */
    private function buildSummary(User $user): array
    {
        $tz = $user->timezone ?: 'UTC';
        $localNow = CarbonImmutable::now('UTC')->setTimezone($tz);
        $localTodayStr = $localNow->toDateString();
        $localToday = $localNow->startOfDay();
        $weekStart = $localToday->subDays(6);

        $today = $this->stepService->getTodaySummary($user);
        $streak = $user->streak()->first();
        $currentStreak = $streak?->current ?? 0;
        $longestStreak = $streak?->longest ?? 0;

        $freezesAvailable = StreakFreeze::query()
            ->where('user_id', $user->id)
            ->whereNull('used_on')
            ->count();

        // Single query for the 7-day calendar strip (streak_days + daily_steps).
        $streakDays = StreakDay::query()
            ->where('user_id', $user->id)
            ->whereBetween('date', [$weekStart->toDateString(), $localTodayStr])
            ->get()
            ->keyBy(fn (StreakDay $d): string => $d->date->toDateString());

        $dailySteps = DailyStep::query()
            ->where('user_id', $user->id)
            ->whereBetween('date', [$weekStart->toDateString(), $localTodayStr])
            ->pluck('steps', 'date')
            ->mapWithKeys(fn ($steps, $date) => [
                CarbonImmutable::parse((string) $date)->toDateString() => (int) $steps,
            ]);

        $weekStrip = [];
        for ($c = $weekStart; $c->lte($localToday); $c = $c->addDay()) {
            $d = $c->toDateString();
            $isToday = ($d === $localTodayStr);
            /** @var StreakDay|null $dayRow */
            $dayRow = $streakDays->get($d);

            $status = $dayRow?->status;
            if ($isToday && $status !== StreakDay::STATUS_MET) {
                $status = 'today';
            } elseif (! $isToday && $status === null) {
                $status = StreakDay::STATUS_MISSED;
            }

            $weekStrip[] = [
                'date' => $d,
                'day_label' => $c->format('D'),
                'steps' => $dailySteps->get($d, 0),
                'status' => $status,
                'is_today' => $isToday,
            ];
        }

        $isEvening = $localNow->hour >= self::EVENING_RISK_HOUR;
        $goalNotMet = $today['steps'] < $today['goal'];
        $streakAtRisk = $isEvening && $goalNotMet && $currentStreak > 0;

        return [
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
                'avatar_url' => $user->resolvedAvatarUrl(),
                'timezone' => $tz,
                'daily_goal' => $today['goal'],
            ],
            'today' => [
                'date' => $today['date'],
                'steps' => $today['steps'],
                'goal' => $today['goal'],
                'remaining_steps' => $today['remaining'],
                'percent' => $today['percent'],
                'distance_m' => $today['distance_m'] ?? 0,
                'calories' => $today['calories'] ?? 0,
                'active_minutes' => $today['active_minutes'] ?? 0,
                'validation_status' => $today['validation_status'] ?? DailyStep::VALIDATION_CLEAN,
                'synced_at' => UserLocalDate::toIso8601Utc($today['synced_at']),
            ],
            'streak' => [
                'current' => $currentStreak,
                'longest' => $longestStreak,
                'last_goal_date' => $streak?->last_goal_date?->toDateString(),
            ],
            'week_strip' => $weekStrip,
            'freezes_available' => $freezesAvailable,
            'streak_at_risk' => $streakAtRisk,
            'active_challenge' => $this->challengeService->activeSummaryForUser($user),
            'friends_walking_now' => $this->cheerService->friendsWalkingNow($user)->all(),
        ];
    }
}
