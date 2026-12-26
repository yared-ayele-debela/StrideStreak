<?php

namespace App\Events;

use App\Models\User;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Fired once per user per local day when they first reach their daily step goal.
 */
class GoalReached
{
    use Dispatchable, SerializesModels;

    public function __construct(
        public readonly User $user,
        public readonly string $date,
        public readonly int $steps,
        public readonly int $goal,
        public readonly int $currentStreak,
    ) {}
}
