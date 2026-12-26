<?php

namespace Database\Factories;

use App\Models\StreakDay;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<StreakDay>
 */
class StreakDayFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'date' => now()->toDateString(),
            'status' => StreakDay::STATUS_MET,
            'is_provisional' => false,
        ];
    }
}
