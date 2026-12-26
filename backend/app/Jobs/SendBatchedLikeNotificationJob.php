<?php

namespace App\Jobs;

use App\Models\AppNotification;
use App\Models\Like;
use App\Models\Post;
use App\Services\NotificationDispatcher;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Cache;

/**
 * Sends a batched like push notification ("Sara liked your post" or
 * "Sara and 4 others liked your post") on the `notifications` queue.
 */
class SendBatchedLikeNotificationJob implements ShouldQueue
{
    use Queueable;

    public function __construct(
        public readonly int $postId,
    ) {
        $this->onQueue('notifications');
    }

    public function handle(NotificationDispatcher $dispatcher): void
    {
        Cache::forget("post_like_batch_queued:{$this->postId}");

        $post = Post::with('user')->find($this->postId);
        if ($post === null || $post->user === null) {
            return;
        }

        // Count distinct external likers (exclude self-likes).
        $likerQuery = Like::query()
            ->where('post_id', $post->id)
            ->where('user_id', '!=', $post->user_id);

        $totalLikers = $likerQuery->count();
        if ($totalLikers === 0) {
            return;
        }

        $latestLike = (clone $likerQuery)
            ->with('user:id,name,username')
            ->latest('id')
            ->first();

        $latestActor = $latestLike?->user;
        if ($latestActor === null) {
            return;
        }

        $others = $totalLikers - 1;
        $body = $others > 0
            ? sprintf('%s and %d %s liked your post', $latestActor->name, $others, $others === 1 ? 'other' : 'others')
            : sprintf('%s liked your post', $latestActor->name);

        $dispatcher->send(
            recipient: $post->user,
            type: AppNotification::TYPE_POST_LIKE,
            title: 'New likes on your post',
            body: $body,
            actor: $latestActor,
            data: [
                'post_id' => $post->id,
                'liker_count' => $totalLikers,
            ],
        );
    }
}
