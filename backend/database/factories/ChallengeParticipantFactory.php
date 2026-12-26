<?php

namespace Database\Factories;

use App\Models\Challenge;
use App\Models\ChallengeParticipant;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends \Illuminate\Database\Eloquent\Factories\Factory<\App\Models\ChallengeParticipant>
 */
class ChallengeParticipantFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'challenge_id' => Challenge::factory(),
            'user_id' => User::factory(),
            'status' => ChallengeParticipant::STATUS_ACCEPTED,
            'total_steps' => 0,
            'joined_at' => now()->utc(),
            'invited_at' => now()->utc(),
        ];
    }

    public function invited(): static
    {
        return $this->state(fn (): array => [
            'status' => ChallengeParticipant::STATUS_INVITED,
            'joined_at' => null,
            'invited_at' => now()->utc(),
        ]);
    }
}
