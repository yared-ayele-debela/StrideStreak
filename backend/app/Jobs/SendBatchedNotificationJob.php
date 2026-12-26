<?php

namespace App\Jobs;

use App\Models\AppNotification;
use App\Models\User;
use App\Services\NotificationService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Cache;

/**
 * Debounced 2-minute batching job for cheers and likes.
 * Collects all notifications sharing `(user_id, group_key)` created since the
 * batch window opened and dispatches a single summarized FCM push.
 */
class SendBatchedNotificationJob implements ShouldQueue
{
    use Queueable;

    public function __construct(
        public readonly int $userId,
        public readonly string $type,
        public readonly string $groupKey,
        public readonly string $windowStartIso,
    ) {
        $this->onQueue('notifications');
    }

    public function handle(NotificationService $notificationService): void
    {
        Cache::forget(NotificationService::batchLockKey($this->userId, $this->groupKey));

        $recipient = User::find($this->userId);
        if ($recipient === null) {
            return;
        }

        if (! $notificationService->shouldSendPush($recipient, $this->type)) {
            return;
        }

        $windowStart = \Carbon\CarbonImmutable::parse($this->windowStartIso)->utc()->toDateTimeString();

        $items = AppNotification::query()
            ->where('user_id', $this->userId)
            ->where('group_key', $this->groupKey)
            ->where('created_at', '>=', $windowStart)
            ->with('actor:id,name,username')
            ->orderByDesc('id')
            ->get();

        if ($items->isEmpty()) {
            return;
        }

        $distinctActors = $items
            ->pluck('actor')
            ->filter()
            ->unique('id')
            ->values();

        $latest = $items->first();
        $latestActor = $distinctActors->first();
        $actorName = $latestActor?->name ?? 'Someone';
        $othersCount = max(0, $distinctActors->count() - 1);
        $data = is_array($latest->data) ? $latest->data : [];

        if ($this->type === AppNotification::TYPE_CHEER) {
            $streakDays = isset($data['streak_days']) && $data['streak_days'] !== null
                ? (int) $data['streak_days']
                : null;
            $postId = $data['post_id'] ?? null;

            $targetText = $postId !== null
                ? 'your post'
                : ($streakDays !== null && $streakDays > 0
                    ? "your {$streakDays}-day streak!"
                    : 'your walk!');

            $body = $othersCount > 0
                ? sprintf('%s and %d %s cheered %s', $actorName, $othersCount, $othersCount === 1 ? 'other' : 'others', $targetText)
                : sprintf('%s cheered %s', $actorName, $targetText);
            $title = 'New cheers!';
        } else {
            $body = $othersCount > 0
                ? sprintf('%s and %d %s liked your post', $actorName, $othersCount, $othersCount === 1 ? 'other' : 'others')
                : sprintf('%s liked your post', $actorName);
            $title = 'New likes on your post';
        }

        $notificationService->dispatchFcmToUser(
            recipient: $recipient,
            type: $this->type,
            title: $title,
            body: $body,
            data: [
                ...$data,
                'notification_id' => $latest->id,
                'group_key' => $this->groupKey,
                'count' => $distinctActors->count() ?: $items->count(),
            ],
        );
    }
}
