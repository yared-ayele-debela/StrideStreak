<?php

namespace App\Console\Commands;

use App\Models\AppNotification;
use App\Models\DailyStep;
use App\Models\User;
use App\Services\NotificationService;
use Carbon\CarbonImmutable;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Cache;

/**
 * Hourly command that queues a "streak at risk" push notification at the user's
 * configured local reminder_time (default 20:00) if today's goal isn't met and
 * current streak > 0.
 *
 * Guarantees:
 *  - Routes through central NotificationService (honoring notification_settings)
 *  - At most once per user per local day (deduplicated via Cache::add)
 *  - Exempt from the 10/day push cap
 */
class SendStreakAtRiskNotifications extends Command
{
    protected $signature = 'streaks:send-at-risk-pushes';

    protected $description = 'Queue streak-at-risk FCM pushes at user-local reminder_time (default 20:00)';

    public function handle(NotificationService $notificationService): int
    {
        $nowUtc = CarbonImmutable::now('UTC');
        $dispatchedCount = 0;

        User::query()
            ->where('notifications_enabled', true)
            ->with(['streak', 'deviceTokens', 'notificationSetting'])
            ->chunkById(200, function ($users) use ($nowUtc, $notificationService, &$dispatchedCount): void {
                $candidates = [];
                $datesByUser = [];

                foreach ($users as $user) {
                    $tz = $user->timezone ?: 'UTC';
                    $localNow = $nowUtc->setTimezone($tz);

                    $reminderTime = $user->notificationSetting?->reminder_time ?? '20:00';
                    $reminderHour = (int) explode(':', $reminderTime)[0];

                    if ($localNow->hour !== $reminderHour) {
                        continue;
                    }

                    $currentStreak = $user->streak?->current ?? 0;
                    if ($currentStreak <= 0 || $user->deviceTokens->isEmpty()) {
                        continue;
                    }

                    if (! $notificationService->shouldSendPush($user, AppNotification::TYPE_STREAK_AT_RISK)) {
                        continue;
                    }

                    $localToday = $localNow->toDateString();
                    $candidates[$user->id] = [
                        'user' => $user,
                        'date' => $localToday,
                        'streak' => $currentStreak,
                    ];
                    $datesByUser[$user->id] = $localToday;
                }

                if ($candidates === []) {
                    return;
                }

                $uniqueDates = array_values(array_unique(array_values($datesByUser)));
                $stepsLookup = DailyStep::query()
                    ->whereIn('user_id', array_keys($candidates))
                    ->whereIn('date', $uniqueDates)
                    ->get()
                    ->keyBy(fn (DailyStep $s): string => $s->user_id.':'.$s->date->toDateString());

                foreach ($candidates as $userId => $entry) {
                    /** @var User $user */
                    $user = $entry['user'];
                    $localToday = $entry['date'];
                    $currentStreak = $entry['streak'];
                    $goal = (int) ($user->daily_goal ?: $user->daily_step_goal ?: 8000);
                    $steps = (int) ($stepsLookup->get("{$userId}:{$localToday}")?->steps ?? 0);

                    if ($steps >= $goal) {
                        continue;
                    }

                    $dedupeKey = "streak_at_risk_sent:{$userId}:{$localToday}";
                    if (! Cache::add($dedupeKey, true, now()->addHours(26))) {
                        continue;
                    }

                    $remaining = max(0, $goal - $steps);
                    $body = sprintf(
                        "You're %s steps from keeping your %d-day streak!",
                        number_format($remaining),
                        $currentStreak,
                    );

                    $notificationService->notify(
                        user: $user,
                        type: AppNotification::TYPE_STREAK_AT_RISK,
                        data: [
                            'date' => $localToday,
                            'remaining_steps' => $remaining,
                            'current_streak' => $currentStreak,
                        ],
                        push: true,
                        title: 'Streak at risk!',
                        body: $body,
                    );

                    $dispatchedCount++;
                }
            });

        $this->info("Queued {$dispatchedCount} streak-at-risk notifications.");

        return self::SUCCESS;
    }
}
