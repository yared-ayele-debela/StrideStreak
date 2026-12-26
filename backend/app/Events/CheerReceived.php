<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Broadcasts a live cheer-received event on the recipient's private channel
 * (`private-users.{userId}`) so mobile badge counters update immediately.
 */
class CheerReceived implements ShouldBroadcast
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    public function __construct(
        public readonly int $recipientId,
        public readonly int $cheerId,
        public readonly int $fromUserId,
        public readonly string $fromUserName,
        public readonly string $cheerType,
        public readonly ?int $postId,
        public readonly ?int $streakDays,
        public readonly int $unreadCheersCount,
        public readonly int $unreadNotificationsCount,
    ) {}

    /**
     * @return list<PrivateChannel>
     */
    public function broadcastOn(): array
    {
        return [
            new PrivateChannel("users.{$this->recipientId}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'cheer.received';
    }

    /**
     * @return array<string, mixed>
     */
    public function broadcastWith(): array
    {
        return [
            'cheer_id' => $this->cheerId,
            'from_user_id' => $this->fromUserId,
            'from_user_name' => $this->fromUserName,
            'type' => $this->cheerType,
            'post_id' => $this->postId,
            'streak_days' => $this->streakDays,
            'unread_cheers_count' => $this->unreadCheersCount,
            'unread_notifications_count' => $this->unreadNotificationsCount,
        ];
    }
}
