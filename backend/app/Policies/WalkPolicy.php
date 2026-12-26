<?php

namespace App\Policies;

use App\Models\Follow;
use App\Models\User;
use App\Models\Walk;
use App\Services\BlockService;

class WalkPolicy
{
    public function view(User $viewer, Walk $walk): bool
    {
        if ($viewer->id === $walk->user_id) {
            return true;
        }

        if (! $walk->is_valid) {
            return false;
        }

        $owner = $walk->relationLoaded('user') ? $walk->user : $walk->user()->first();
        if ($owner === null) {
            return false;
        }

        if (app(BlockService::class)->isBlockedBetween($viewer, $owner)) {
            return false;
        }

        if (! $owner->is_private) {
            return true;
        }

        return Follow::query()
            ->where('follower_id', $viewer->id)
            ->where('following_id', $owner->id)
            ->where('status', Follow::STATUS_ACCEPTED)
            ->exists();
    }

    public function delete(User $user, Walk $walk): bool
    {
        return $walk->user_id === $user->id;
    }

    public function post(User $user, Walk $walk): bool
    {
        return $walk->user_id === $user->id;
    }
}
