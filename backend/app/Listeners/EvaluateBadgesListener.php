<?php

namespace App\Listeners;

use App\Events\ChallengeWon;
use App\Events\LeaguePromoted;
use App\Events\PostCreated;
use App\Events\StepsSynced;
use App\Events\StreakMilestoneReached;
use App\Services\BadgeService;

/**
 * Evaluates data-driven badges across all domain events (StepsSynced,
 * StreakMilestoneReached, ChallengeWon, LeaguePromoted, PostCreated).
 */
class EvaluateBadgesListener
{
    public function __construct(
        private readonly BadgeService $badgeService,
    ) {}

    public function handleStepsSynced(StepsSynced $event): void
    {
        if (! $event->countsForCompetition) {
            return;
        }

        $this->badgeService->syncUserTotalSteps($event->user);
        $this->badgeService->evaluate($event->user->fresh() ?? $event->user, BadgeService::TRIGGER_STEPS);
    }

    public function handleStreakMilestone(StreakMilestoneReached $event): void
    {
        $this->badgeService->evaluate($event->user, BadgeService::TRIGGER_STREAK);
    }

    public function handleChallengeWon(ChallengeWon $event): void
    {
        $this->badgeService->evaluate($event->winner, BadgeService::TRIGGER_CHALLENGE);
    }

    public function handleLeaguePromoted(LeaguePromoted $event): void
    {
        $this->badgeService->evaluate($event->user, BadgeService::TRIGGER_LEAGUE);
    }

    public function handlePostCreated(PostCreated $event): void
    {
        $this->badgeService->evaluate($event->user, BadgeService::TRIGGER_POST);
    }
}
