<?php

namespace Database\Factories;

use App\Models\Challenge;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends \Illuminate\Database\Eloquent\Factories\Factory<\App\Models\Challenge>
 */
class ChallengeFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        $start = now()->utc()->toDateString();

        return [
            'creator_id' => User::factory(),
            'name' => fake()->words(3, true),
            'type' => Challenge::TYPE_GROUP,
            'duration_days' => 7,
            'start_date' => $start,
            'end_date' => now()->utc()->addDays(6)->toDateString(),
            'status' => Challenge::STATUS_ACTIVE,
            'winner_id' => null,
            'is_tie' => false,
            'share_code' => Challenge::generateUniqueShareCode(),
        ];
    }

    public function duel(): static
    {
        return $this->state(fn (): array => [
            'type' => Challenge::TYPE_DUEL,
            'status' => Challenge::STATUS_PENDING,
            'start_date' => null,
            'end_date' => null,
        ]);
    }

    public function pending(): static
    {
        return $this->state(fn (): array => [
            'status' => Challenge::STATUS_PENDING,
        ]);
    }
}
