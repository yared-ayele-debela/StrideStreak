<?php

namespace App\Services;

use App\Models\DailyStep;
use App\Models\StepBatch;
use App\Models\StepFlag;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;

/**
 * Anti-cheat validation engine for StrideStreak step data.
 *
 * All thresholds are read dynamically from config('stride.anti_cheat.*') so
 * production tuning and test overrides require zero code changes.
 *
 * Checks:
 *  - rate_exceeded (high): any hourly bucket exceeds max_steps_per_hour
 *  - daily_exceeded (high): daily total exceeds max_steps_per_day
 *  - uniform_pattern (medium): >= N active hours have suspiciously identical counts
 *  - manual_entry (medium): is_manual = true (never counts toward competitions)
 *  - overlap (medium): contradictory hourly totals vs daily total or overlapping batches
 *  - future_timestamp (high): batch timestamps beyond clock-skew tolerance in user timezone
 *  - impossible_jump (medium): massive spike far above user's 30-day average
 */
class StepValidationService
{
    /**
     * Fast synchronous validation invoked inside the POST /steps/sync pipeline.
     *
     * @param  list<array{hour: int, steps: int}>  $hourly
     * @return array{status: string, message: string, reasons: list<string>, counts_for_competition: bool}
     */
    public function validateSyncedDay(
        User $user,
        DailyStep $step,
        array $hourly = [],
        bool $hourlyLoaded = false,
    ): array {
        $date = $step->date->toDateString();
        $totalSteps = (int) $step->steps;

        if (! $hourlyLoaded && $hourly === []) {
            $hourly = StepBatch::query()
                ->where('user_id', $user->id)
                ->where('date', $date)
                ->get(['hour', 'steps'])
                ->map(fn (StepBatch $b): array => ['hour' => (int) $b->hour, 'steps' => (int) $b->steps])
                ->all();
        }

        $flags = $this->evaluateChecks($user, $date, $totalSteps, (bool) $step->is_manual, $hourly);

        if ($flags === []) {
            if (! $step->is_validated || $step->validation_status !== DailyStep::VALIDATION_CLEAN) {
                $step->forceFill([
                    'is_validated' => true,
                    'validation_status' => DailyStep::VALIDATION_CLEAN,
                ])->saveQuietly();
            }

            return [
                'status' => DailyStep::VALIDATION_CLEAN,
                'message' => 'Steps verified.',
                'reasons' => [],
                'counts_for_competition' => true,
            ];
        }

        $hasMediumOrHigh = false;
        $reasons = [];

        foreach ($flags as $flagData) {
            $reasons[] = $flagData['reason'];
            if (in_array($flagData['severity'], [StepFlag::SEVERITY_MEDIUM, StepFlag::SEVERITY_HIGH], true)) {
                $hasMediumOrHigh = true;
            }

            // Deduplicate pending flags per (user, date, reason).
            StepFlag::updateOrCreate(
                [
                    'user_id' => $user->id,
                    'date' => $date,
                    'reason' => $flagData['reason'],
                    'status' => StepFlag::STATUS_PENDING,
                ],
                [
                    'severity' => $flagData['severity'],
                    'details' => $flagData['details'],
                    'metadata' => $flagData['details'],
                ],
            );
        }

        $isHeld = $hasMediumOrHigh || (bool) $step->is_manual;
        $status = $isHeld ? DailyStep::VALIDATION_HELD : DailyStep::VALIDATION_CLEAN;

        $step->forceFill([
            'is_validated' => ! $isHeld,
            'validation_status' => $status,
        ])->saveQuietly();

        $this->applyShadowExclusionIfThresholdReached($user);

        $friendlyMessage = $step->is_manual
            ? 'Manual step entries are saved to your personal log and excluded from competitions.'
            : ($isHeld
                ? 'Your steps were saved and are under a quick automatic review before counting toward leagues and challenges.'
                : 'Steps verified.');

        return [
            'status' => $status,
            'message' => $friendlyMessage,
            'reasons' => array_values(array_unique($reasons)),
            'counts_for_competition' => ! $isHeld && ! $step->is_manual,
        ];
    }

    /**
     * Deeper nightly audit over the user's last 7 days of daily_steps and
     * step_batches to catch cross-day anomalies (e.g. multi-day uniform shaker
     * patterns or sudden jumps discovered after backfill).
     */
    public function auditLastSevenDays(User $user): int
    {
        $cutoff = CarbonImmutable::now($user->timezone ?: 'UTC')->subDays(7)->toDateString();

        $recentSteps = DailyStep::query()
            ->where('user_id', $user->id)
            ->where('date', '>=', $cutoff)
            ->orderBy('date')
            ->get();

        if ($recentSteps->isEmpty()) {
            return 0;
        }

        $dates = $recentSteps->map(fn (DailyStep $s): string => $s->date->toDateString())->all();
        $batchesByDate = StepBatch::query()
            ->where('user_id', $user->id)
            ->whereIn('date', $dates)
            ->get()
            ->groupBy(fn (StepBatch $b): string => $b->date->toDateString());

        $flagsCreated = 0;

        foreach ($recentSteps as $step) {
            // Skip days already explicitly approved or rejected by an admin.
            if ($step->validation_status === DailyStep::VALIDATION_REJECTED) {
                continue;
            }
            $alreadyApproved = StepFlag::query()
                ->where('user_id', $user->id)
                ->where('date', $step->date->toDateString())
                ->where('status', StepFlag::STATUS_APPROVED)
                ->exists();
            if ($alreadyApproved) {
                continue;
            }

            $hourly = ($batchesByDate->get($step->date->toDateString()) ?? collect())
                ->map(fn (StepBatch $b): array => ['hour' => (int) $b->hour, 'steps' => (int) $b->steps])
                ->all();

            $result = $this->validateSyncedDay($user, $step, $hourly, hourlyLoaded: true);
            if ($result['reasons'] !== []) {
                $flagsCreated += count($result['reasons']);
            }
        }

        return $flagsCreated;
    }

    /**
     * Legacy validate() entry point preserved for StepValidationServiceTest compatibility.
     *
     * @param  array<string, mixed>  $payload
     * @return array{status: string, reasons: list<string>, held: bool}
     */
    public function validate(User $user, array $payload): array
    {
        $reasons = [];
        $metadata = $payload['metadata'] ?? [];
        $date = (string) $payload['date'];
        $steps = (int) $payload['steps'];
        $batches = $payload['batches'] ?? [];

        if (count($batches) === 0) {
            $batches = [[
                'steps' => $steps,
                'start_at' => $date.'T00:00:00',
                'end_at' => $date.'T23:59:59',
            ]];
        }

        $skewMinutes = (int) config('stride.anti_cheat.future_clock_skew_minutes', 15);
        $maxHourly = (int) config('stride.anti_cheat.max_steps_per_hour', 12000);
        $maxDaily = (int) config('stride.anti_cheat.max_steps_per_day', 60000);

        foreach ($batches as $batch) {
            $start = CarbonImmutable::parse($batch['start_at'], $user->timezone ?: 'UTC');
            $end = CarbonImmutable::parse($batch['end_at'], $user->timezone ?: 'UTC');

            if ($end->gt(now($user->timezone ?: 'UTC')->addMinutes($skewMinutes))) {
                $reasons['future_timestamp'] = StepFlag::SEVERITY_HIGH;
            }
            if ($start->greaterThan($end)) {
                $reasons['invalid_timestamp_range'] = StepFlag::SEVERITY_MEDIUM;
            }
            if ($this->overlapsExistingTimestampRange($user, $start, $end)) {
                $reasons['overlapping_batch'] = StepFlag::SEVERITY_MEDIUM;
            }

            $batchSteps = (int) ($batch['steps'] ?? 0);
            $hours = max(1, $start->diffInHours($end));
            $hourlyEstimate = (int) round($batchSteps / $hours);
            if ($hourlyEstimate > $maxHourly) {
                $reasons['excessive_hourly_steps'] = StepFlag::SEVERITY_HIGH;
            }
        }

        if ($steps > $maxDaily) {
            $reasons['excessive_daily_steps'] = StepFlag::SEVERITY_HIGH;
        }
        if ($this->hasUniformHourlyPattern($batches)) {
            $reasons['uniform_step_pattern'] = StepFlag::SEVERITY_MEDIUM;
        }

        $source = strtolower((string) ($metadata['source'] ?? $payload['source'] ?? ''));
        $deviceKind = strtolower((string) ($metadata['device_kind'] ?? ''));
        if (in_array($source, ['manual', 'manually_entered', 'user_entered'], true)
            || in_array($deviceKind, ['manual', 'keyboard', 'unknown'], true)) {
            $reasons['manual_entry'] = StepFlag::SEVERITY_MEDIUM;
        }

        $uniqueReasons = array_keys($reasons);
        $status = $uniqueReasons === [] ? 'approved' : 'held';

        if ($uniqueReasons !== []) {
            foreach ($reasons as $reason => $severity) {
                StepFlag::create([
                    'user_id' => $user->id,
                    'date' => $date,
                    'reason' => $reason,
                    'severity' => $severity,
                    'status' => StepFlag::STATUS_PENDING,
                    'details' => array_merge($metadata, [
                        'steps' => $steps,
                        'batch_count' => count($batches),
                    ]),
                    'metadata' => array_merge($metadata, [
                        'steps' => $steps,
                        'batch_count' => count($batches),
                    ]),
                ]);
            }
            $this->applyShadowExclusionIfThresholdReached($user);
        }

        return [
            'status' => $status,
            'reasons' => $uniqueReasons,
            'held' => $status === 'held',
        ];
    }

    /**
     * Evaluate all synchronous anti-cheat rules for a synced day.
     *
     * @param  list<array{hour: int, steps: int}>  $hourly
     * @return list<array{reason: string, severity: string, details: array<string, mixed>}>
     */
    private function evaluateChecks(
        User $user,
        string $date,
        int $totalSteps,
        bool $isManual,
        array $hourly,
    ): array {
        $flags = [];

        $maxHourly = (int) config('stride.anti_cheat.max_steps_per_hour', 12000);
        $maxDaily = (int) config('stride.anti_cheat.max_steps_per_day', 60000);
        $maxJumpRatio = (float) config('stride.anti_cheat.max_daily_increase_ratio', 4.0);
        $minJumpSteps = (int) config('stride.anti_cheat.min_jump_steps', 35000);
        $minHistoryDays = (int) config('stride.anti_cheat.min_history_days_for_jump', 7);

        // 1. Hourly rate exceeded
        $peakHour = null;
        $peakHourSteps = 0;
        $hourlySum = 0;

        foreach ($hourly as $bucket) {
            $hSteps = (int) ($bucket['steps'] ?? 0);
            $hourlySum += $hSteps;
            if ($hSteps > $peakHourSteps) {
                $peakHourSteps = $hSteps;
                $peakHour = (int) ($bucket['hour'] ?? 0);
            }
        }

        if ($peakHourSteps > $maxHourly) {
            $flags[] = [
                'reason' => StepFlag::REASON_RATE_EXCEEDED,
                'severity' => StepFlag::SEVERITY_HIGH,
                'details' => [
                    'hour' => $peakHour,
                    'steps' => $peakHourSteps,
                    'limit' => $maxHourly,
                ],
            ];
        }

        // 2. Daily total exceeded
        if ($totalSteps > $maxDaily) {
            $flags[] = [
                'reason' => StepFlag::REASON_DAILY_EXCEEDED,
                'severity' => StepFlag::SEVERITY_HIGH,
                'details' => [
                    'total_steps' => $totalSteps,
                    'limit' => $maxDaily,
                ],
            ];
        }

        // 3. Perfectly uniform hourly pattern (phone-shaker signature)
        if ($this->hasUniformHourlyPattern($hourly)) {
            $flags[] = [
                'reason' => StepFlag::REASON_UNIFORM_PATTERN,
                'severity' => StepFlag::SEVERITY_MEDIUM,
                'details' => [
                    'bucket_count' => count($hourly),
                    'tolerance' => (float) config('stride.anti_cheat.uniform_pattern_tolerance', 0.05),
                ],
            ];
        }

        // 4. Manual entry (always excluded from competitions)
        if ($isManual) {
            $flags[] = [
                'reason' => StepFlag::REASON_MANUAL_ENTRY,
                'severity' => StepFlag::SEVERITY_MEDIUM,
                'details' => [
                    'total_steps' => $totalSteps,
                ],
            ];
        }

        // 5. Contradictory / overlapping hourly sum vs daily total
        if ($hourlySum > 0 && $totalSteps > 500 && $hourlySum > (int) round($totalSteps * 1.25)) {
            $flags[] = [
                'reason' => StepFlag::REASON_OVERLAP,
                'severity' => StepFlag::SEVERITY_MEDIUM,
                'details' => [
                    'hourly_sum' => $hourlySum,
                    'reported_total' => $totalSteps,
                ],
            ];
        }

        // 6. Sudden impossible jump vs user's 30-day average
        if ($totalSteps >= $minJumpSteps) {
            $windowStart = CarbonImmutable::parse($date)->subDays(30)->toDateString();
            $history = DailyStep::query()
                ->where('user_id', $user->id)
                ->where('date', '>=', $windowStart)
                ->where('date', '<', $date)
                ->where('validation_status', DailyStep::VALIDATION_CLEAN)
                ->pluck('steps');

            if ($history->count() >= $minHistoryDays) {
                $avg = (float) $history->avg();
                if ($avg > 0 && $totalSteps > ($avg * $maxJumpRatio)) {
                    $flags[] = [
                        'reason' => StepFlag::REASON_IMPOSSIBLE_JUMP,
                        'severity' => StepFlag::SEVERITY_MEDIUM,
                        'details' => [
                            'total_steps' => $totalSteps,
                            'thirty_day_avg' => round($avg, 1),
                            'ratio' => round($totalSteps / $avg, 2),
                            'max_ratio' => $maxJumpRatio,
                        ],
                    ];
                }
            }
        }

        return $flags;
    }

    /**
     * Detects robotic/shaker step patterns where many active hours share
     * nearly identical step counts (low coefficient of variation).
     *
     * @param  list<array<string, mixed>>  $batches
     */
    private function hasUniformHourlyPattern(array $batches): bool
    {
        $minSteps = (int) config('stride.anti_cheat.uniform_pattern_minimum_steps', 100);
        $minBuckets = (int) config('stride.anti_cheat.uniform_pattern_minimum_buckets', 6);
        $tolerance = (float) config(
            'stride.anti_cheat.uniform_pattern_tolerance',
            config('stride.anti_cheat.uniform_pattern_max_cv', 0.05),
        );

        /** @var Collection<int, int> $values */
        $values = collect($batches)
            ->pluck('steps')
            ->map(fn ($value): int => (int) $value)
            ->filter(fn (int $value): bool => $value >= $minSteps)
            ->values();

        if ($values->count() < $minBuckets) {
            return false;
        }

        $mean = (float) $values->avg();
        if ($mean <= 0) {
            return false;
        }

        $variance = (float) $values->map(fn (int $v): float => ($v - $mean) ** 2)->avg();
        $cv = sqrt($variance) / $mean;

        return $cv <= $tolerance;
    }

    private function overlapsExistingTimestampRange(User $user, CarbonImmutable $start, CarbonImmutable $end): bool
    {
        return DailyStep::query()
            ->where('user_id', $user->id)
            ->whereNotNull('batch_start_at')
            ->whereNotNull('batch_end_at')
            ->where('batch_start_at', '<', $end)
            ->where('batch_end_at', '>', $start)
            ->exists();
    }

    private function applyShadowExclusionIfThresholdReached(User $user): void
    {
        $windowDays = (int) config('stride.anti_cheat.exclusion_window_days', 30);
        $threshold = (int) config('stride.anti_cheat.flags_before_exclusion', 3);

        $cutoff = now()->utc()->subDays($windowDays);
        $flagCount = StepFlag::query()
            ->where('user_id', $user->id)
            ->where('status', '!=', StepFlag::STATUS_APPROVED)
            ->where('created_at', '>=', $cutoff)
            ->count();

        if ($flagCount >= $threshold) {
            $user->forceFill([
                'leaderboard_excluded' => true,
                'shadow_excluded' => true,
            ])->saveQuietly();
        }
    }
}
