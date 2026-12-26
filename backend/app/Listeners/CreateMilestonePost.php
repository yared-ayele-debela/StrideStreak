<?php

namespace App\Listeners;

use App\Events\StreakMilestoneReached;
use App\Models\Post;

/**
 * Auto-creates a milestone feed post once per (user, streak milestone) when
 * StreakMilestoneReached fires (7, 30, 100, 200, 365 days).
 */
class CreateMilestonePost
{
    public function handle(StreakMilestoneReached $event): void
    {
        $alreadyExists = Post::query()
            ->where('user_id', $event->user->id)
            ->where('type', Post::TYPE_MILESTONE)
            ->where('streak_days', $event->milestone)
            ->exists();

        if ($alreadyExists) {
            return;
        }

        Post::create([
            'user_id' => $event->user->id,
            'type' => Post::TYPE_MILESTONE,
            'caption' => "Hit a {$event->milestone}-day walking streak!",
            'streak_days' => $event->milestone,
            'meta' => [
                'milestone_date' => $event->date,
            ],
            'visibility' => $event->user->is_private
                ? Post::VISIBILITY_FOLLOWERS
                : Post::VISIBILITY_PUBLIC,
        ]);
    }
}
