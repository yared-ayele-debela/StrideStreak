<?php

namespace App\Policies;

use App\Models\User;

class UserPolicy
{
    public function view(User $actor, User $target): bool
    {
        if ($actor->id === $target->id) {
            return true;
        }

        return ! $target->is_private;
    }

    public function update(User $actor, User $target): bool
    {
        return $actor->id === $target->id;
    }

    public function uploadAvatar(User $actor, User $target): bool
    {
        return $actor->id === $target->id;
    }

    public function completeOnboarding(User $actor, User $target): bool
    {
        return $actor->id === $target->id;
    }
}
