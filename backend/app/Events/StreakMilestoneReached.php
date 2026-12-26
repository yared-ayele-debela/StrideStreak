<?php

namespace App\Events;

use App\Models\User;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Fired when a user's streak hits a milestone (7, 30, 100, 200, 365 days).
 */
class StreakMilestoneReached
{
    use Dispatchable, SerializesModels;

    public function __construct(
        public readonly User $user,
        public readonly int $milestone,
        public readonly string $date,
    ) {}
}
