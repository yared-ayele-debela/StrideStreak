<?php

namespace Database\Factories;

use App\Models\DailyStep;
use App\Models\StepBatch;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<StepBatch>
 */
class StepBatchFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'date' => now()->toDateString(),
            'hour' => fake()->numberBetween(0, 23),
            'steps' => fake()->numberBetween(100, 2500),
            'source' => fake()->randomElement(DailyStep::ALLOWED_SOURCES),
            'recorded_at' => now()->utc(),
        ];
    }
}
