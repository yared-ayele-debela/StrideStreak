<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Broadcasts live like and comment count updates over a private Reverb channel
 * for a specific post (`private-posts.{postId}`).
 */
class PostEngagementUpdated implements ShouldBroadcast
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    public function __construct(
        public readonly int $postId,
        public readonly int $likesCount,
        public readonly int $commentsCount,
    ) {}

    /**
     * @return list<PrivateChannel>
     */
    public function broadcastOn(): array
    {
        return [
            new PrivateChannel("posts.{$this->postId}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'post.engagement.updated';
    }

    /**
     * @return array{post_id: int, likes_count: int, comments_count: int}
     */
    public function broadcastWith(): array
    {
        return [
            'post_id' => $this->postId,
            'likes_count' => $this->likesCount,
            'comments_count' => $this->commentsCount,
        ];
    }
}
