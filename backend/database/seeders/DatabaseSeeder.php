<?php

namespace Database\Seeders;

use App\Models\User;
use App\Models\DailyStep;
// use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        $this->call([
            LeagueTierSeeder::class,
            BadgeSeeder::class,
        ]);

        $demo = User::factory()->create([
            'name' => 'Test User',
            'email' => 'test@example.com',
            'username' => 'test_walker',
            'bio' => 'Walking one happy streak at a time.',
            'daily_step_goal' => 8000,
            'timezone' => 'UTC',
        ]);
        foreach (range(0, 13) as $offset) {
            DailyStep::updateOrCreate(
                ['user_id' => $demo->id, 'date' => now()->subDays($offset)->toDateString()],
                ['steps' => max(1000, 4200 + (($offset * 1379) % 6200))]
            );
        }
        $names = ['Maya Miles', 'Leo Strides', 'Nora Steps', 'Sam Swift'];
        foreach ($names as $index => $name) {
            $user = User::factory()->create([
                'name' => $name,
                'username' => str($name)->slug('_')->toString(),
                'daily_step_goal' => 8000,
                'timezone' => 'UTC',
            ]);
            DailyStep::create([
                'user_id' => $user->id,
                'date' => now()->toDateString(),
                'steps' => [11250, 9850, 8340, 7210][$index],
            ]);
        }
    }
}
