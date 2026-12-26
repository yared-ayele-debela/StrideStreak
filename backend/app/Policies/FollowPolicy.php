<?php

namespace App\Policies;

use App\Models\Follow;
use App\Models\User;
use App\Services\BlockService;

class FollowPolicy
{
    public function accept(User $user, Follow $follow): bool
    {
        return $follow->following_id === $user->id
            && $follow->status === Follow::STATUS_PENDING;
    }

    public function decline(User $user, Follow $follow): bool
    {
        return $follow->following_id === $user->id
            && $follow->status === Follow::STATUS_PENDING;
    }

    /**
     * Followers/following lists are visible only if:
     *  - Neither user has blocked the other, AND
     *  - Viewing own profile, OR target is public, OR viewer is an accepted follower.
     */
    public function viewConnections(User $viewer, User $target): bool
    {
        if (app(BlockService::class)->isBlockedBetween($viewer, $target)) {
            return false;
        }

        if ($viewer->id === $target->id || ! $target->is_private) {
            return true;
        }

        return Follow::query()
            ->where('follower_id', $viewer->id)
            ->where('following_id', $target->id)
            ->where('status', Follow::STATUS_ACCEPTED)
            ->exists();
    }
}
