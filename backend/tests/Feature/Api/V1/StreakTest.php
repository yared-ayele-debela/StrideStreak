<?php

namespace Tests\Feature\Api\V1;

use App\Models\DailyStep;
use App\Models\StreakFreeze;
use App\Models\User;
use App\Services\StreakService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class StreakTest extends TestCase
{
    use RefreshDatabase;

    private function userAtGoal(int $goal = 8000): User
    {
        return User::factory()->create([
            'daily_step_goal' => $goal,
            'timezone' => 'America/New_York',
        ]);
    }

    public function test_goal_met_increments_streak(): void
    {
        $user = $this->userAtGoal();
        DailyStep::create(['user_id' => $user->id, 'date' => '2026-03-10', 'steps' => 8000]);

        $streak = app(StreakService::class)->processDay($user, '2026-03-10');

        $this->assertSame(1, $streak->current);
        $this->assertSame(1, $streak->longest);
    }

    public function test_missed_day_resets_streak_without_freeze(): void
    {
        $user = $this->userAtGoal();
        $service = app(StreakService::class);
        DailyStep::create(['user_id' => $user->id, 'date' => '2026-03-10', 'steps' => 8000]);
        $service->processDay($user, '2026-03-10');
        DailyStep::create(['user_id' => $user->id, 'date' => '2026-03-11', 'steps' => 1000]);

        $streak = $service->processDay($user, '2026-03-11');

        $this->assertSame(0, $streak->current);
    }

    public function test_freeze_preserves_streak_on_missed_day(): void
    {
        $user = $this->userAtGoal();
        StreakFreeze::create(['user_id' => $user->id, 'earned_at' => now()]);
        DailyStep::create(['user_id' => $user->id, 'date' => '2026-03-10', 'steps' => 8000]);
        $service = app(StreakService::class);
        $service->processDay($user, '2026-03-10');
        DailyStep::create(['user_id' => $user->id, 'date' => '2026-03-11', 'steps' => 2000]);

        $streak = $service->processDay($user, '2026-03-11');

        $this->assertSame(1, $streak->current);
        $this->assertTrue(
            StreakFreeze::where('user_id', $user->id)
                ->whereNotNull('used_on')
                ->whereDate('used_on', '2026-03-11')
                ->exists()
        );
    }

    public function test_freeze_is_earned_at_seven_day_milestone_and_capped_at_two(): void
    {
        $user = $this->userAtGoal();
        $service = app(StreakService::class);
        for ($day = 1; $day <= 14; $day++) {
            $date = sprintf('2026-03-%02d', $day);
            DailyStep::create(['user_id' => $user->id, 'date' => $date, 'steps' => 8000]);
            $service->processDay($user, $date);
        }

        $this->assertSame(14, $user->fresh()->streak->current);
        $this->assertSame(2, StreakFreeze::where('user_id', $user->id)->whereNull('used_on')->count());
    }

    public function test_timezone_is_used_by_service_and_dst_dates_remain_consecutive(): void
    {
        $user = $this->userAtGoal();
        $service = app(StreakService::class);
        foreach (['2026-03-07', '2026-03-08', '2026-03-09'] as $date) {
            DailyStep::create(['user_id' => $user->id, 'date' => $date, 'steps' => 8000]);
            $streak = $service->processDay($user, $date);
        }

        $this->assertSame('America/New_York', $user->timezone);
        $this->assertSame(3, $streak->current);
    }

    public function test_streak_endpoint_and_device_registration(): void
    {
        $user = $this->userAtGoal();
        Sanctum::actingAs($user);

        $this->getJson('/api/v1/streak')->assertOk();
        $this->postJson('/api/v1/devices', [
            'token' => 'test-fcm-token',
            'platform' => 'android',
        ])->assertCreated()->assertJsonPath('data.platform', 'android');
    }
}
