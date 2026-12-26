<?php

namespace App\Listeners;

use App\Events\StepsSynced;
use App\Services\ChallengeService;

/**
 * Updates active challenge participant totals and day-by-day step breakdowns
 * inside a transaction whenever validated competition steps are synced.
 */
class UpdateChallengesOnStepsSynced
{
    public function __construct(
        private readonly ChallengeService $challengeService,
    ) {}

    public function handle(StepsSynced $event): void
    {
        if (! $event->countsForCompetition) {
            return;
        }

        $this->challengeService->syncUserFromSteps($event->user, $event->date);
    }
}
