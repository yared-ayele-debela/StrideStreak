<?php

namespace App\Services;

use App\Jobs\SendBatchedNotificationJob;
use App\Jobs\SendFcmNotification;
use App\Models\AppNotification;
use App\Models\NotificationSetting;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Cache;

/**
 * Central in-app notification & push delivery service.
 *
 * Responsibilities:
 *  - Persist rows in the custom `notifications` table (with optional `group_key`)
 *  - Honor user global `notifications_enabled` + granular `notification_settings`
 *  - Enforce a 10/day per-user FCM push cap (exempting streak & challenge results)
 *  - Batch high-frequency cheer & like pushes over a 2-minute debounce window
 */
class NotificationService
{
    public const DAILY_PUSH_CAP = 10;
    public const BATCH_WINDOW_MINUTES = 2;

    /**
     * Notification types exempt from the 10/day push cap.
     *
     * @var list<string>
     */
    private const CAP_EXEMPT_TYPES = [
        AppNotification::TYPE_STREAK_AT_RISK,
        AppNotification::TYPE_GOAL_REACHED,
        AppNotification::TYPE_CHALLENGE_COMPLETED,
        AppNotification::TYPE_CHALLENGE_RESULT,
    ];

    /**
     * Notification types batched over a 2-minute debounce window when a group_key is given.
     *
     * @var list<string>
     */
    private const BATCHED_TYPES = [
        AppNotification::TYPE_CHEER,
        AppNotification::TYPE_POST_LIKE,
    ];

    public static function batchLockKey(int $userId, string $groupKey): string
    {
        return "notif_batch:{$userId}:".md5($groupKey);
    }

    /**
     * Store an in-app notification and optionally queue an FCM push (immediate or batched).
     *
     * @param  array<string, mixed>  $data
     */
    public function notify(
        User $user,
        string $type,
        array $data = [],
        bool $push = true,
        ?User $actor = null,
        ?string $title = null,
        ?string $body = null,
        ?string $groupKey = null,
    ): AppNotification {
        $resolvedTitle = $title ?? $this->defaultTitle($type);
        $resolvedBody = $body ?? $this->defaultBody($type, $actor, $data);

        $notification = AppNotification::create([
            'user_id' => $user->id,
            'actor_id' => $actor?->id,
            'type' => $type,
            'title' => $resolvedTitle,
            'body' => $resolvedBody,
            'data' => $data,
            'group_key' => $groupKey,
        ]);

        if (! $push) {
            return $notification;
        }

        if (! $this->shouldSendPush($user, $type)) {
            return $notification;
        }

        // Batch cheers and likes over a 2-minute debounce window when group_key is provided.
        if ($groupKey !== null && in_array($type, self::BATCHED_TYPES, true)) {
            $lockKey = self::batchLockKey($user->id, $groupKey);
            if (Cache::add($lockKey, true, now()->addMinutes(self::BATCH_WINDOW_MINUTES)->addSeconds(15))) {
                SendBatchedNotificationJob::dispatch(
                    userId: $user->id,
                    type: $type,
                    groupKey: $groupKey,
                    windowStartIso: now()->utc()->subSeconds(5)->toIso8601String(),
                )
                    ->onQueue('notifications')
                    ->delay(now()->addMinutes(self::BATCH_WINDOW_MINUTES));
            }

            return $notification;
        }

        $this->dispatchFcmToUser(
            recipient: $user,
            type: $type,
            title: $resolvedTitle,
            body: $resolvedBody,
            data: [
                ...$data,
                'notification_id' => $notification->id,
            ],
        );

        return $notification;
    }

    /**
     * Check global flag + category-specific notification_settings for a user.
     */
    public function shouldSendPush(User $user, string $type): bool
    {
        if (! $user->notifications_enabled) {
            return false;
        }

        $setting = $user->relationLoaded('notificationSetting')
            ? $user->notificationSetting
            : NotificationSetting::where('user_id', $user->id)->first();

        if ($setting === null) {
            return true;
        }

        $column = $this->settingColumnForType($type);
        if ($column === null) {
            return true;
        }

        return (bool) $setting->getAttribute($column);
    }

    /**
     * Dispatch FCM pushes to all registered tokens of $recipient while enforcing
     * the 10/day per-user push cap (exempting streak & challenge results).
     *
     * @param  array<string, mixed>  $data
     */
    public function dispatchFcmToUser(
        User $recipient,
        string $type,
        string $title,
        string $body,
        array $data = [],
    ): bool {
        $tokens = $recipient->deviceTokens()->pluck('token');
        if ($tokens->isEmpty()) {
            return false;
        }

        if (! $this->consumeDailyPushQuota($recipient, $type)) {
            return false;
        }

        $stringData = ['type' => $type];
        foreach ($data as $k => $v) {
            if ($v !== null && is_scalar($v)) {
                $stringData[(string) $k] = (string) $v;
            }
        }

        foreach ($tokens as $token) {
            SendFcmNotification::dispatch(
                token: (string) $token,
                title: $title,
                body: $body,
                data: $stringData,
            )->onQueue('notifications');
        }

        return true;
    }

    /**
     * Returns true if this push is within the user's daily quota (or exempt).
     */
    public function consumeDailyPushQuota(User $recipient, string $type): bool
    {
        if (in_array($type, self::CAP_EXEMPT_TYPES, true)) {
            return true;
        }

        $todayUtc = CarbonImmutable::now('UTC')->toDateString();
        $capKey = "push_daily_count:{$recipient->id}:{$todayUtc}";

        $current = (int) Cache::get($capKey, 0);
        if ($current >= self::DAILY_PUSH_CAP) {
            return false;
        }

        Cache::put($capKey, $current + 1, now()->addHours(26));

        return true;
    }

    private function settingColumnForType(string $type): ?string
    {
        return match ($type) {
            AppNotification::TYPE_STREAK_AT_RISK,
            AppNotification::TYPE_GOAL_REACHED => 'streak_reminders',

            AppNotification::TYPE_CHEER => 'cheers',

            AppNotification::TYPE_NEW_FOLLOWER,
            AppNotification::TYPE_FOLLOWER,
            AppNotification::TYPE_FOLLOW_REQUEST,
            AppNotification::TYPE_FOLLOW_REQUEST_ACCEPTED,
            AppNotification::TYPE_REQUEST_ACCEPTED => 'follows',

            AppNotification::TYPE_CHALLENGE_INVITE,
            AppNotification::TYPE_CHALLENGE_ACCEPTED,
            AppNotification::TYPE_CHALLENGE_COMPLETED,
            AppNotification::TYPE_CHALLENGE_RESULT => 'challenges',

            AppNotification::TYPE_LEAGUE_RESULT => 'leagues',

            AppNotification::TYPE_POST_LIKE,
            AppNotification::TYPE_POST_COMMENT,
            AppNotification::TYPE_COMMENT_REPLY => 'likes_comments',

            default => null,
        };
    }

    private function defaultTitle(string $type): string
    {
        return match ($type) {
            AppNotification::TYPE_CHEER => 'New cheer!',
            AppNotification::TYPE_BADGE_EARNED => 'Badge unlocked!',
            AppNotification::TYPE_STREAK_AT_RISK => 'Streak at risk!',
            AppNotification::TYPE_GOAL_REACHED => 'Daily goal reached!',
            AppNotification::TYPE_POST_LIKE => 'New like',
            AppNotification::TYPE_POST_COMMENT => 'New comment',
            AppNotification::TYPE_COMMENT_REPLY => 'New reply',
            AppNotification::TYPE_CHALLENGE_INVITE => 'Challenge invite',
            AppNotification::TYPE_CHALLENGE_RESULT,
            AppNotification::TYPE_CHALLENGE_COMPLETED => 'Challenge complete',
            AppNotification::TYPE_LEAGUE_RESULT => 'Weekly league results',
            default => 'StrideStreak',
        };
    }

    /**
     * @param  array<string, mixed>  $data
     */
    private function defaultBody(string $type, ?User $actor, array $data): string
    {
        $name = $actor?->name ?? 'Someone';

        return match ($type) {
            AppNotification::TYPE_CHEER => "{$name} cheered you on!",
            AppNotification::TYPE_BADGE_EARNED => 'You unlocked '.($data['badge_name'] ?? 'a new badge').'!',
            AppNotification::TYPE_GOAL_REACHED => 'You hit your daily step goal!',
            default => 'You have a new notification.',
        };
    }
}
