<?php

namespace App\Policies;

use App\Models\Challenge;
use App\Models\ChallengeParticipant;
use App\Models\User;

class ChallengePolicy
{
    public function viewAny(User $user): bool
    {
        return true;
    }

    /**
     * Only participants (invited or accepted) may view a challenge.
     */
    public function view(User $user, Challenge $challenge): bool
    {
        return $challenge->participants()
            ->where('user_id', $user->id)
            ->whereIn('status', [
                ChallengeParticipant::STATUS_ACCEPTED,
                ChallengeParticipant::STATUS_INVITED,
            ])
            ->exists();
    }

    public function create(User $user): bool
    {
        return true;
    }

    public function invite(User $user, Challenge $challenge): bool
    {
        return $challenge->creator_id === $user->id;
    }

    public function update(User $user, Challenge $challenge): bool
    {
        return $challenge->creator_id === $user->id;
    }

    public function cancel(User $user, Challenge $challenge): bool
    {
        return $challenge->creator_id === $user->id;
    }

    public function delete(User $user, Challenge $challenge): bool
    {
        return $challenge->creator_id === $user->id;
    }
}
