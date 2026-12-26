<?php

namespace App\Listeners;

use App\Events\StepsSynced;
use App\Services\LeagueService;

/**
 * Updates weekly league steps (using validated steps only) whenever StepsSynced fires.
 */
class UpdateLeagueOnStepsSynced
{
    public function __construct(
        private readonly LeagueService $leagueService,
    ) {}

    public function handle(StepsSynced $event): void
    {
        if (! $event->countsForCompetition) {
            return;
        }

        $this->leagueService->syncUserFromSteps($event->user);
    }
}
