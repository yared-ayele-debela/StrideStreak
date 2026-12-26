<?php

namespace App\Events;

use App\Models\User;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Dispatched after a user's daily steps have been committed to the database.
 * Downstream listeners (streaks, leagues, challenges, badges) subscribe here.
 *
 * When $countsForCompetition is false (held or manual steps), competition
 * features (leagues, challenges, badges) exclude the entry until approved.
 */
class StepsSynced
{
    use Dispatchable, SerializesModels;

    public function __construct(
        public readonly User $user,
        public readonly string $date,
        public readonly int $steps,
        public readonly int $previousSteps,
        public readonly bool $countsForCompetition = true,
    ) {}
}
