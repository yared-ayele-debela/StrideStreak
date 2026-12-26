<?php

namespace App\Services;

use App\Models\AppNotification;
use App\Models\User;

/**
 * Facade delegating directly to the central NotificationService so all earlier
 * features (follows, likes, comments, challenges, leagues) automatically honor
 * notification_settings, daily push caps, and centralized token cleanup.
 */
class NotificationDispatcher
{
    public function __construct(
        private readonly NotificationService $notificationService,
    ) {}

    /**
     * @param  array<string, mixed>  $data
     */
    public function send(
        User $recipient,
        string $type,
        string $title,
        string $body,
        ?User $actor = null,
        array $data = [],
        ?string $groupKey = null,
        bool $push = true,
    ): AppNotification {
        return $this->notificationService->notify(
            user: $recipient,
            type: $type,
            data: $data,
            push: $push,
            actor: $actor,
            title: $title,
            body: $body,
            groupKey: $groupKey,
        );
    }
}
