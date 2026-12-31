<?php

namespace App\Services;

use App\Events\StepsSynced;
use App\Models\DailyStep;
use App\Models\StepBatch;
use App\Models\User;
use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Handles high-throughput, idempotent step synchronization and date-range
 * queries using each user's IANA timezone for local day boundaries.
 */
class StepService
{
    public function __construct(
        private readonly StepValidationService $validationService,
    ) {}

    /**
     * Sync 1..7 days of step totals and optional hourly step batches, running
     * fast synchronous anti-cheat validation and returning both synced rows
     * and the user-facing validation summary.
     *
     * @param  list<array<string, mixed>>  $entries
     * @return array{steps: Collection<int, DailyStep>, validation: array{status: string, message: string}}
     */
    public function syncWithValidation(User $user, array $entries): array
    {
        $validationSummary = [
            'status' => DailyStep::VALIDATION_CLEAN,
            'message' => 'Steps verified.',
        ];

        $steps = $this->syncInternal($user, $entries, $validationSummary);

        return [
            'steps' => $steps,
            'validation' => $validationSummary,
        ];
    }

    /**
     * Sync 1..7 days of step totals and optional hourly step batches inside a
     * single database transaction using bulk upserts (no N+1 queries).
     *
     * Idempotency rule:
     *  - Re-sending the same day updates it in place.
     *  - Daily steps never decrease unless `is_correction` is explicitly true.
     *
     * @param  list<array{
     *     date: string,
     *     total_steps: int,
     *     distance_m?: ?int,
     *     calories?: ?int,
     *     active_minutes?: ?int,
     *     source?: string,
     *     is_manual?: bool,
     *     is_correction?: bool,
     *     hourly?: list<array{hour: int, steps: int}>
     * }>  $entries
     * @return Collection<int, DailyStep>
     */
    public function sync(User $user, array $entries): Collection
    {
        $summary = [
            'status' => DailyStep::VALIDATION_CLEAN,
            'message' => 'Steps verified.',
        ];

        return $this->syncInternal($user, $entries, $summary);
    }

    /**
     * @param  list<array<string, mixed>>  $entries
     * @param  array{status: string, message: string}  $validationSummary
     * @return Collection<int, DailyStep>
     */
    private function syncInternal(User $user, array $entries, array &$validationSummary): Collection
    {
        if ($entries === []) {
            return collect();
        }

        // Collapse duplicate dates within the same request cleanly.
        $mergedEntries = $this->collapseDuplicateDates($entries);
        $dates = array_keys($mergedEntries);
        $nowUtc = now()->utc();
        $nowUtcString = $nowUtc->toDateTimeString();

        $eventsToDispatch = [];

        /** @var Collection<int, DailyStep> $syncedRows */
        $syncedRows = DB::transaction(function () use (
            $user,
            $mergedEntries,
            $dates,
            $nowUtcString,
            &$eventsToDispatch,
        ): Collection {
            // 1. Single SELECT for all existing daily rows being touched.
            /** @var Collection<string, DailyStep> $existingDaily */
            $existingDaily = DailyStep::query()
                ->where('user_id', $user->id)
                ->whereIn('date', $dates)
                ->get()
                ->keyBy(fn (DailyStep $step): string => $step->date->toDateString());

            // 2. Single SELECT for existing hourly rows only if hourly payloads exist.
            $datesWithHourly = [];
            foreach ($mergedEntries as $date => $entry) {
                if (! empty($entry['hourly'])) {
                    $datesWithHourly[] = $date;
                }
            }

            /** @var Collection<string, StepBatch> $existingBatches */
            $existingBatches = $datesWithHourly === []
                ? collect()
                : StepBatch::query()
                    ->where('user_id', $user->id)
                    ->whereIn('date', $datesWithHourly)
                    ->get()
                    ->keyBy(fn (StepBatch $batch): string => $batch->date->toDateString().':'.$batch->hour);

            $dailyUpsertRows = [];
            $batchUpsertRows = [];

            foreach ($mergedEntries as $date => $entry) {
                /** @var DailyStep|null $existing */
                $existing = $existingDaily->get($date);
                $previousSteps = $existing?->steps ?? 0;
                $incomingSteps = (int) $entry['total_steps'];
                $isCorrection = (bool) ($entry['is_correction'] ?? false);

                // Prevent monotonic regression unless explicitly flagged as a correction.
                $shouldKeepExistingSteps = $existing !== null
                    && $incomingSteps < $previousSteps
                    && ! $isCorrection;

                $finalSteps = $shouldKeepExistingSteps ? $previousSteps : $incomingSteps;
                $source = (string) ($entry['source'] ?? $existing?->source ?? DailyStep::SOURCE_PEDOMETER);
                $isManual = (bool) ($entry['is_manual'] ?? $existing?->is_manual ?? false);

                $distanceM = $this->resolveMetric(
                    incoming: $entry['distance_m'] ?? null,
                    existing: $existing?->distance_m,
                    allowDecrease: $isCorrection || ! $shouldKeepExistingSteps,
                );
                $calories = $this->resolveMetric(
                    incoming: $entry['calories'] ?? null,
                    existing: $existing?->calories,
                    allowDecrease: $isCorrection || ! $shouldKeepExistingSteps,
                );
                $activeMinutes = $this->resolveMetric(
                    incoming: $entry['active_minutes'] ?? null,
                    existing: $existing?->active_minutes,
                    allowDecrease: $isCorrection || ! $shouldKeepExistingSteps,
                );

                $dailyUpsertRows[] = [
                    'user_id' => $user->id,
                    'date' => $date,
                    'steps' => $finalSteps,
                    'distance_m' => $distanceM,
                    'calories' => $calories,
                    'active_minutes' => $activeMinutes,
                    'source' => $source,
                    'is_manual' => $isManual,
                    'synced_at' => $nowUtcString,
                    'is_validated' => true,
                    'validation_status' => DailyStep::VALIDATION_CLEAN,
                    'created_at' => $nowUtcString,
                    'updated_at' => $nowUtcString,
                ];

                $eventsToDispatch[] = [
                    'date' => $date,
                    'steps' => $finalSteps,
                    'previous_steps' => $previousSteps,
                ];

                foreach ($entry['hourly'] ?? [] as $bucket) {
                    $hour = (int) $bucket['hour'];
                    $incomingHourSteps = (int) $bucket['steps'];
                    $existingBucket = $existingBatches->get($date.':'.$hour);

                    $finalHourSteps = ($existingBucket !== null
                        && $incomingHourSteps < $existingBucket->steps
                        && ! $isCorrection)
                        ? $existingBucket->steps
                        : $incomingHourSteps;

                    $batchUpsertRows[] = [
                        'user_id' => $user->id,
                        'date' => $date,
                        'hour' => $hour,
                        'steps' => $finalHourSteps,
                        'source' => $source,
                        'recorded_at' => $nowUtcString,
                        'created_at' => $nowUtcString,
                        'updated_at' => $nowUtcString,
                    ];
                }
            }

            // 3. Single bulk upsert for daily_steps.
            DailyStep::upsert(
                $dailyUpsertRows,
                ['user_id', 'date'],
                [
                    'steps',
                    'distance_m',
                    'calories',
                    'active_minutes',
                    'source',
                    'is_manual',
                    'synced_at',
                    'is_validated',
                    'validation_status',
                    'updated_at',
                ],
            );

            // 4. Single bulk upsert for step_batches when hourly data is provided.
            if ($batchUpsertRows !== []) {
                StepBatch::upsert(
                    $batchUpsertRows,
                    ['user_id', 'date', 'hour'],
                    ['steps', 'source', 'recorded_at', 'updated_at'],
                );
            }

            // 5. Single SELECT returning freshly committed rows in chronological order.
            return DailyStep::query()
                ->where('user_id', $user->id)
                ->whereIn('date', $dates)
                ->orderBy('date')
                ->get();
        });

        // Run fast synchronous anti-cheat validation per synced day.
        $stepsByDate = $syncedRows->keyBy(fn (DailyStep $s): string => $s->date->toDateString());
        $competitionFlags = [];

        foreach ($mergedEntries as $date => $entry) {
            /** @var DailyStep|null $stepRow */
            $stepRow = $stepsByDate->get($date);
            if ($stepRow === null) {
                continue;
            }

            $hourly = array_values($entry['hourly'] ?? []);
            $result = $this->validationService->validateSyncedDay(
                $user,
                $stepRow,
                $hourly,
                hourlyLoaded: true,
            );

            $competitionFlags[$date] = $result['counts_for_competition'];

            if ($result['status'] !== DailyStep::VALIDATION_CLEAN) {
                $validationSummary = [
                    'status' => $result['status'],
                    'message' => $result['message'],
                ];
            }
        }

        // Dispatch StepsSynced events strictly AFTER the DB transaction commits.
        foreach ($eventsToDispatch as $payload) {
            event(new StepsSynced(
                user: $user,
                date: $payload['date'],
                steps: $payload['steps'],
                previousSteps: $payload['previous_steps'],
                countsForCompetition: $competitionFlags[$payload['date']] ?? true,
            ));
        }

        return $syncedRows;
    }

    /**
     * Build today's step summary in the user's local timezone.
     *
     * @return array{
     *     date: string,
     *     steps: int,
     *     goal: int,
     *     remaining: int,
     *     percent: float,
     *     distance_m: ?int,
     *     calories: ?int,
     *     active_minutes: ?int,
     *     source: ?string,
     *     is_manual: bool,
     *     synced_at: ?CarbonImmutable
     * }
     */
    public function getTodaySummary(User $user): array
    {
        $today = UserLocalDate::forUser($user);
        $goal = (int) ($user->daily_goal ?: 8000);

        $row = DailyStep::query()
            ->where('user_id', $user->id)
            ->where('date', $today)
            ->first();

        $steps = $row?->steps ?? 0;
        $remaining = max(0, $goal - $steps);
        $percent = $goal > 0
            ? round(min(100.0, ($steps / $goal) * 100), 1)
            : 0.0;

        return [
            'date' => $today,
            'steps' => $steps,
            'goal' => $goal,
            'remaining' => $remaining,
            'percent' => $percent,
            'distance_m' => $row?->distance_m,
            'calories' => $row?->calories,
            'active_minutes' => $row?->active_minutes,
            'source' => $row?->source,
            'is_manual' => (bool) ($row?->is_manual ?? false),
            'validation_status' => $row?->validation_status ?? DailyStep::VALIDATION_CLEAN,
            'synced_at' => $row?->synced_at ? CarbonImmutable::instance($row->synced_at)->utc() : null,
        ];
    }

    /**
     * Return a contiguous 7-day series ending on the user's local today.
     *
     * @return array{
     *     start_date: string,
     *     end_date: string,
     *     goal: int,
     *     total_steps: int,
     *     average_steps: int,
     *     days_goal_met: int,
     *     days: list<array<string, mixed>>
     * }
     */
    public function getWeekSummary(User $user): array
    {
        $today = CarbonImmutable::parse(UserLocalDate::forUser($user))->startOfDay();
        $start = $today->subDays(6);

        return $this->buildRangeSummary($user, $start, $today);
    }

    /**
     * Return every day in the given YYYY-MM calendar month with aggregates.
     *
     * @return array{
     *     month: string,
     *     start_date: string,
     *     end_date: string,
     *     goal: int,
     *     total_steps: int,
     *     average_steps: int,
     *     days_goal_met: int,
     *     days: list<array<string, mixed>>
     * }
     */
    public function getMonthSummary(User $user, string $yearMonth): array
    {
        $start = CarbonImmutable::createFromFormat('!Y-m', $yearMonth)->startOfMonth();
        $end = $start->endOfMonth()->startOfDay();

        $summary = $this->buildRangeSummary($user, $start, $end);

        return [
            'month' => $yearMonth,
            ...$summary,
        ];
    }

    /**
     * @return array{
     *     start_date: string,
     *     end_date: string,
     *     goal: int,
     *     total_steps: int,
     *     average_steps: int,
     *     days_goal_met: int,
     *     days: list<array<string, mixed>>
     * }
     */
    private function buildRangeSummary(
        User $user,
        CarbonImmutable $start,
        CarbonImmutable $end,
    ): array {
        $startDate = $start->toDateString();
        $endDate = $end->toDateString();
        $goal = (int) ($user->daily_goal ?: 8000);

        /** @var Collection<string, DailyStep> $rows */
        $rows = DailyStep::query()
            ->where('user_id', $user->id)
            ->whereBetween('date', [$startDate, $endDate])
            ->orderBy('date')
            ->get()
            ->keyBy(fn (DailyStep $step): string => $step->date->toDateString());

        $days = [];
        $totalSteps = 0;
        $daysGoalMet = 0;

        for ($cursor = $start; $cursor->lte($end); $cursor = $cursor->addDay()) {
            $dateStr = $cursor->toDateString();
            /** @var DailyStep|null $row */
            $row = $rows->get($dateStr);
            $steps = $row?->steps ?? 0;
            $goalMet = $steps >= $goal;

            $totalSteps += $steps;
            if ($goalMet) {
                $daysGoalMet++;
            }

            $days[] = [
                'date' => $dateStr,
                'steps' => $steps,
                'goal' => $goal,
                'goal_met' => $goalMet,
                'distance_m' => $row?->distance_m,
                'calories' => $row?->calories,
                'active_minutes' => $row?->active_minutes,
                'source' => $row?->source,
                'is_manual' => (bool) ($row?->is_manual ?? false),
                'validation_status' => $row?->validation_status ?? DailyStep::VALIDATION_CLEAN,
                'synced_at' => UserLocalDate::toIso8601Utc($row?->synced_at),
            ];
        }

        $dayCount = max(1, count($days));

        return [
            'start_date' => $startDate,
            'end_date' => $endDate,
            'goal' => $goal,
            'total_steps' => $totalSteps,
            'average_steps' => (int) round($totalSteps / $dayCount),
            'days_goal_met' => $daysGoalMet,
            'days' => $days,
        ];
    }

    /**
     * Collapse duplicate date entries within the same request payload so each
     * date is processed at most once in the upsert batch.
     *
     * @param  list<array<string, mixed>>  $entries
     * @return array<string, array<string, mixed>>
     */
    private function collapseDuplicateDates(array $entries): array
    {
        $collapsed = [];

        foreach ($entries as $entry) {
            $date = (string) $entry['date'];
            if (! isset($collapsed[$date])) {
                $collapsed[$date] = $entry;
                continue;
            }

            $prev = $collapsed[$date];
            $isCorrection = (bool) ($entry['is_correction'] ?? false);
            $prevSteps = (int) $prev['total_steps'];
            $nextSteps = (int) $entry['total_steps'];

            if ($isCorrection || $nextSteps >= $prevSteps) {
                $collapsed[$date] = array_merge($prev, $entry);
            }
        }

        ksort($collapsed);

        return $collapsed;
    }

    private function resolveMetric(?int $incoming, ?int $existing, bool $allowDecrease): ?int
    {
        if ($incoming === null) {
            return $existing;
        }
        if ($existing === null || $allowDecrease) {
            return $incoming;
        }

        return max($existing, $incoming);
    }
}
