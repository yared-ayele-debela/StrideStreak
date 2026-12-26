<?php

namespace Database\Factories;

use App\Models\Post;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<Post>
 */
class PostFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'type' => Post::TYPE_MANUAL,
            'caption' => fake()->sentence(10),
            'image_path' => null,
            'streak_days' => null,
            'meta' => null,
            'visibility' => Post::VISIBILITY_PUBLIC,
            'likes_count' => 0,
            'comments_count' => 0,
        ];
    }

    public function followersOnly(): static
    {
        return $this->state(fn () => ['visibility' => Post::VISIBILITY_FOLLOWERS]);
    }

    public function milestone(int $days = 7): static
    {
        return $this->state(fn () => [
            'type' => Post::TYPE_MILESTONE,
            'streak_days' => $days,
            'caption' => "Reached a {$days}-day walking streak!",
        ]);
    }
}
