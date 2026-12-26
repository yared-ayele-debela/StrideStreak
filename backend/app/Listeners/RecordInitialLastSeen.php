<?php

namespace App\Listeners;

use App\Events\UserRegistered;

class RecordInitialLastSeen
{
    public function handle(UserRegistered $event): void
    {
        if ($event->user->last_seen_at === null) {
            $event->user->forceFill(['last_seen_at' => now()->utc()])->saveQuietly();
        }
    }
}
