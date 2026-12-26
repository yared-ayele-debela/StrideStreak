<?php

namespace Database\Factories;

use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    protected static ?string $password;

    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        $goal = 8000;

        return [
            'name' => fake()->name(),
            'username' => strtolower(fake()->unique()->bothify('walker_#####')),
            'email' => fake()->unique()->safeEmail(),
            'email_verified_at' => now(),
            'password' => static::$password ??= Hash::make('password'),
            'google_id' => null,
            'avatar_path' => null,
            'bio' => null,
            'daily_goal' => $goal,
            'daily_step_goal' => $goal,
            'timezone' => 'UTC',
            'is_private' => false,
            'onboarding_completed_at' => now(),
            'last_seen_at' => now(),
            'remember_token' => Str::random(10),
        ];
    }

    public function unverified(): static
    {
        return $this->state(fn (array $attributes) => [
            'email_verified_at' => null,
        ]);
    }

    public function needsOnboarding(): static
    {
        return $this->state(fn (array $attributes) => [
            'username' => null,
            'onboarding_completed_at' => null,
        ]);
    }

    public function googleOnly(?string $googleId = null): static
    {
        return $this->state(fn (array $attributes) => [
            'password' => null,
            'google_id' => $googleId ?? 'google_'.Str::random(16),
        ]);
    }
}
