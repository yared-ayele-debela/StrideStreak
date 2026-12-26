<?php

namespace App\Listeners;

use App\Events\ChallengeWon;

/**
 * Awards the "Challenge Winner" badge to the winner of a completed challenge.
 */
class AwardChallengeWinnerBadge
{
    public const BADGE_KEY = 'challenge_winner';

    public function handle(ChallengeWon $event): void
    {
        $winner = $event->winner->fresh();
        if ($winner === null) {
            return;
        }

        $badges = is_array($winner->badges) ? $winner->badges : [];
        $badges[] = self::BADGE_KEY;
        $badges[] = self::BADGE_KEY.'_'.$event->challenge->id;

        $winner->forceFill([
            'badges' => array_values(array_unique($badges)),
        ])->saveQuietly();
    }
}
