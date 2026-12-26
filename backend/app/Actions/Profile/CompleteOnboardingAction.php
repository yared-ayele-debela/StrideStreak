<?php

namespace App\Actions\Profile;

use App\Models\User;

class CompleteOnboardingAction
{
    /**
     * @param  array{username: string, daily_goal: int, timezone?: string, bio?: ?string}  $data
     */
    public function execute(User $user, array $data): User
    {
        $updates = [
            'username' => $data['username'],
            'daily_goal' => $data['daily_goal'],
            'daily_step_goal' => $data['daily_goal'],
            'onboarding_completed_at' => $user->onboarding_completed_at ?? now()->utc(),
        ];

        if (isset($data['timezone'])) {
            $updates['timezone'] = $data['timezone'];
        }

        if (array_key_exists('bio', $data)) {
            $updates['bio'] = $data['bio'];
        }

        $user->update($updates);

        return $user->fresh();
    }
}
