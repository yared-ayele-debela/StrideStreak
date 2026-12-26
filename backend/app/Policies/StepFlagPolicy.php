<?php

namespace App\Policies;

use App\Models\StepFlag;
use App\Models\User;

class StepFlagPolicy
{
    public function viewAny(User $user): bool
    {
        return (bool) $user->is_admin;
    }

    public function review(User $user, StepFlag $flag): bool
    {
        return (bool) $user->is_admin;
    }

    public function manageExclusion(User $user): bool
    {
        return (bool) $user->is_admin;
    }
}
