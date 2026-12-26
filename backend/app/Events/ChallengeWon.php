<?php

namespace App\Events;

use App\Models\Challenge;
use App\Models\User;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Dispatched when a completed challenge has a winner so badge & milestone
 * listeners can award the "Challenge Winner" badge.
 */
class ChallengeWon
{
    use Dispatchable, SerializesModels;

    public function __construct(
        public readonly Challenge $challenge,
        public readonly User $winner,
    ) {}
}
