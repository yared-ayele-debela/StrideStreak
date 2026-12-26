<?php

namespace Tests\Unit;

use App\Models\DailyStep;
use App\Models\User;
use App\Services\StepValidationService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class StepValidationServiceTest extends TestCase
{
    use RefreshDatabase;

    public function test_legitimate_health_batch_is_approved(): void
    {
        $user = User::factory()->create(['timezone' => 'UTC']);
        $batches = [];
        for ($hour = 0; $hour < 8; $hour++) {
            $batches[] = [
                'steps' => 400 + $hour * 23,
                'start_at' => "2026-06-10T{$hour}:00:00",
                'end_at' => "2026-06-10T{$hour}:59:59",
            ];
        }

        $result = app(StepValidationService::class)->validate($user, [
            'date' => '2026-06-10',
            'steps' => 5000,
            'source' => 'health_connect',
            'metadata' => ['device_kind' => 'wearable'],
            'batches' => $batches,
        ]);

        $this->assertTrue($result['status'] === 'approved');
        $this->assertSame([], $result['reasons']);
    }

    public function test_future_timestamp_is_held(): void
    {
        $user = User::factory()->create(['timezone' => 'UTC']);
        $result = app(StepValidationService::class)->validate($user, [
            'date' => '2099-01-01',
            'steps' => 100,
            'source' => 'healthkit',
            'metadata' => ['device_kind' => 'watch'],
            'batches' => [[
                'steps' => 100,
                'start_at' => '2099-01-01T10:00:00',
                'end_at' => '2099-01-01T10:30:00',
            ]],
        ]);

        $this->assertContains('future_timestamp', $result['reasons']);
    }

    public function test_overlapping_batch_is_held(): void
    {
        $user = User::factory()->create(['timezone' => 'UTC']);
        DailyStep::create([
            'user_id' => $user->id,
            'date' => '2026-06-10',
            'steps' => 1000,
            'batch_start_at' => '2026-06-10 09:00:00',
            'batch_end_at' => '2026-06-10 10:00:00',
        ]);

        $result = app(StepValidationService::class)->validate($user, [
            'date' => '2026-06-10',
            'steps' => 500,
            'source' => 'healthkit',
            'batches' => [[
                'steps' => 500,
                'start_at' => '2026-06-10T09:30:00',
                'end_at' => '2026-06-10T09:45:00',
            ]],
        ]);

        $this->assertContains('overlapping_batch', $result['reasons']);
    }

    public function test_perfect_uniform_pattern_and_manual_entry_are_flagged(): void
    {
        $user = User::factory()->create(['timezone' => 'UTC']);
        $batches = [];
        for ($hour = 0; $hour < 8; $hour++) {
            $batches[] = [
                'steps' => 500,
                'start_at' => "2026-06-10T{$hour}:00:00",
                'end_at' => "2026-06-10T{$hour}:59:59",
            ];
        }

        $result = app(StepValidationService::class)->validate($user, [
            'date' => '2026-06-10',
            'steps' => 4000,
            'source' => 'manual',
            'metadata' => ['device_kind' => 'manual'],
            'batches' => $batches,
        ]);

        $this->assertContains('uniform_step_pattern', $result['reasons']);
        $this->assertContains('manual_entry', $result['reasons']);
    }

    public function test_three_flags_shadow_exclude_user(): void
    {
        $user = User::factory()->create(['timezone' => 'UTC']);
        $service = app(StepValidationService::class);
        for ($day = 1; $day <= 3; $day++) {
            $service->validate($user, [
                'date' => "2026-06-0{$day}",
                'steps' => 70000,
                'source' => 'healthkit',
                'batches' => [[
                    'steps' => 70000,
                    'start_at' => "2026-06-0{$day}T10:00:00",
                    'end_at' => "2026-06-0{$day}T10:30:00",
                ]],
            ]);
        }

        $this->assertTrue($user->fresh()->shadow_excluded);
    }
}
