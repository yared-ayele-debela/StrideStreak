<?php

namespace App\Listeners;

use App\Events\StepsSynced;
use App\Services\HomeSummaryService;
use App\Services\LeaderboardService;
use App\Services\StreakService;

/**
 * Reacts to StepsSynced by:
 *  1. Invalidating cached Home, Streak, and Global Leaderboard payloads in Redis.
 *  2. Provisionally marking today as met (firing GoalReached / StreakMilestoneReached once)
 *     or safely re-evaluating backfilled past dates.
 */
class HandleStepsSyncedForStreak
{
    public function __construct(
        private readonly StreakService $streakService,
        private readonly HomeSummaryService $homeSummaryService,
        private readonly LeaderboardService $leaderboardService,
    ) {}

    public function handle(StepsSynced $event): void
    {
        $this->homeSummaryService->forget($event->user);
        $this->streakService->forgetOverviewCache($event->user);

        if ($event->countsForCompetition) {
            $this->leaderboardService->invalidateGlobalCache($event->user);
        }

        $this->streakService->handleStepsSynced($event->user, $event->date, $event->steps);
    }
}
