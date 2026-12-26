<?php

use App\Events\StepsSynced;
use App\Jobs\AuditRecentStepsJob;
use App\Models\DailyStep;
use App\Models\StepBatch;
use App\Models\StepFlag;
use App\Models\User;
use App\Services\StepValidationService;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Event;
use Laravel\Sanctum\Sanctum;

it('flags realistic cheating scenarios: shaker uniform pattern, 50k/hr, manual entry, overlap, and impossible jump', function () {
    Event::fake([StepsSynced::class]);
    $this->travelTo(CarbonImmutable::parse('2026-12-20 18:00:00', 'UTC'));

    $cheater = User::factory()->create(['timezone' => 'UTC']);
    Sanctum::actingAs($cheater);

    // 1. Phone shaker uniform hourly pattern (identical 850 steps across 7 hours)
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-16',
        'total_steps' => 5950,
        'source' => 'pedometer',
        'hourly' => [
            ['hour' => 8, 'steps' => 850],
            ['hour' => 9, 'steps' => 850],
            ['hour' => 10, 'steps' => 850],
            ['hour' => 11, 'steps' => 850],
            ['hour' => 12, 'steps' => 850],
            ['hour' => 13, 'steps' => 850],
            ['hour' => 14, 'steps' => 850],
        ],
    ])->assertOk()
        ->assertJsonPath('validation.status', 'held')
        ->assertJsonPath('data.validation_status', 'held')
        ->assertJsonPath('data.is_validated', false);

    expect(StepFlag::where('user_id', $cheater->id)->where('reason', StepFlag::REASON_UNIFORM_PATTERN)->exists())->toBeTrue();

    // 2. 50,000 steps in a single hour -> rate_exceeded (high)
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-17',
        'total_steps' => 50000,
        'source' => 'health_connect',
        'hourly' => [
            ['hour' => 10, 'steps' => 50000],
        ],
    ])->assertOk()
        ->assertJsonPath('validation.status', 'held');

    expect(StepFlag::where('user_id', $cheater->id)
        ->where('reason', StepFlag::REASON_RATE_EXCEEDED)
        ->where('severity', StepFlag::SEVERITY_HIGH)
        ->exists())->toBeTrue();

    // 3. Manual entry -> flagged & never counts toward competitions
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-18',
        'total_steps' => 9000,
        'source' => 'healthkit',
        'is_manual' => true,
    ])->assertOk()
        ->assertJsonPath('validation.status', 'held');

    Event::assertDispatched(StepsSynced::class, fn (StepsSynced $e) =>
        $e->date === '2026-12-18' && $e->countsForCompetition === false
    );

    // 3 flags within 30 days -> shadow leaderboard exclusion triggered silently!
    expect($cheater->fresh()->leaderboard_excluded)->toBeTrue();
    // User cannot see leaderboard_excluded on GET /me
    $this->getJson('/api/v1/me')
        ->assertOk()
        ->assertJsonMissingPath('data.leaderboard_excluded');

    // 4. Impossible jump on a low-baseline user (avg 2,000/day -> 45,000 jump)
    $jumper = User::factory()->create(['timezone' => 'UTC']);
    for ($d = 1; $d <= 10; $d++) {
        DailyStep::create([
            'user_id' => $jumper->id,
            'date' => sprintf('2026-12-%02d', $d),
            'steps' => 2000,
            'validation_status' => DailyStep::VALIDATION_CLEAN,
            'is_validated' => true,
        ]);
    }
    Sanctum::actingAs($jumper);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 45000,
        'source' => 'health_connect',
        'hourly' => [
            ['hour' => 7, 'steps' => 9000],
            ['hour' => 8, 'steps' => 11000],
            ['hour' => 9, 'steps' => 8500],
            ['hour' => 10, 'steps' => 10200],
            ['hour' => 11, 'steps' => 6300],
        ],
    ])->assertOk()
        ->assertJsonPath('validation.status', 'held');

    expect(StepFlag::where('user_id', $jumper->id)->where('reason', StepFlag::REASON_IMPOSSIBLE_JUMP)->exists())->toBeTrue();
});

it('avoids false positives on legitimate long hikes, marathons, and timezone travel', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-20 20:00:00', 'UTC'));

    // 1. Long hike day (26,500 steps with natural hourly variation)
    $hiker = User::factory()->create(['timezone' => 'America/Denver']);
    Sanctum::actingAs($hiker);

    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 26500,
        'source' => 'healthkit',
        'hourly' => [
            ['hour' => 7, 'steps' => 2400],
            ['hour' => 8, 'steps' => 5200],
            ['hour' => 9, 'steps' => 4100],
            ['hour' => 10, 'steps' => 6100],
            ['hour' => 11, 'steps' => 3300],
            ['hour' => 12, 'steps' => 1200],
            ['hour' => 13, 'steps' => 4200],
        ],
    ])->assertOk()
        ->assertJsonPath('validation.status', 'clean')
        ->assertJsonPath('data.is_validated', true);

    // 2. Marathon day (48,000 steps for an active runner averaging 14k/day)
    $runner = User::factory()->create(['timezone' => 'UTC']);
    for ($d = 1; $d <= 10; $d++) {
        DailyStep::create([
            'user_id' => $runner->id,
            'date' => sprintf('2026-12-%02d', $d),
            'steps' => 14000,
            'validation_status' => DailyStep::VALIDATION_CLEAN,
            'is_validated' => true,
        ]);
    }
    Sanctum::actingAs($runner);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 48000,
        'source' => 'health_connect',
        'hourly' => [
            ['hour' => 7, 'steps' => 10200],
            ['hour' => 8, 'steps' => 11400],
            ['hour' => 9, 'steps' => 11100],
            ['hour' => 10, 'steps' => 9800],
            ['hour' => 11, 'steps' => 5500],
        ],
    ])->assertOk()
        ->assertJsonPath('validation.status', 'clean');

    // 3. Travel across timezones (America/New_York -> Europe/London)
    $traveler = User::factory()->create(['timezone' => 'Europe/London']);
    Sanctum::actingAs($traveler);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 11200,
        'source' => 'healthkit',
        'hourly' => [
            ['hour' => 9, 'steps' => 3100],
            ['hour' => 14, 'steps' => 4800],
            ['hour' => 18, 'steps' => 3300],
        ],
    ])->assertOk()
        ->assertJsonPath('validation.status', 'clean');

    expect(StepFlag::whereIn('user_id', [$hiker->id, $runner->id, $traveler->id])->count())->toBe(0);
});

it('honors config threshold overrides and nightly audit job', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-20 12:00:00', 'UTC'));
    config()->set('stride.anti_cheat.max_steps_per_hour', 3000);

    $user = User::factory()->create(['timezone' => 'UTC']);
    Sanctum::actingAs($user);

    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 3500,
        'source' => 'health_connect',
        'hourly' => [['hour' => 9, 'steps' => 3500]],
    ])->assertOk()
        ->assertJsonPath('validation.status', 'held');

    // Nightly audit job catches unflagged suspicious batches from the last 7 days
    $auditUser = User::factory()->create(['timezone' => 'UTC']);
    DailyStep::create([
        'user_id' => $auditUser->id,
        'date' => '2026-12-19',
        'steps' => 4000,
        'validation_status' => DailyStep::VALIDATION_CLEAN,
        'is_validated' => true,
    ]);
    StepBatch::create([
        'user_id' => $auditUser->id,
        'date' => '2026-12-19',
        'hour' => 11,
        'steps' => 4000,
        'source' => 'pedometer',
        'recorded_at' => now(),
    ]);

    (new AuditRecentStepsJob)->handle(app(StepValidationService::class));

    expect(StepFlag::where('user_id', $auditUser->id)->where('reason', StepFlag::REASON_RATE_EXCEEDED)->exists())->toBeTrue();
});

it('enforces admin-only review endpoints, releases held steps on approve, and toggles exclusion', function () {
    Event::fake([StepsSynced::class]);
    $this->travelTo(CarbonImmutable::parse('2026-12-20 12:00:00', 'UTC'));

    $regularUser = User::factory()->create(['is_admin' => false]);
    $admin = User::factory()->create(['is_admin' => true]);

    $step = DailyStep::create([
        'user_id' => $regularUser->id,
        'date' => '2026-12-20',
        'steps' => 65000,
        'validation_status' => DailyStep::VALIDATION_HELD,
        'is_validated' => false,
    ]);

    $flag = StepFlag::create([
        'user_id' => $regularUser->id,
        'date' => '2026-12-20',
        'reason' => StepFlag::REASON_DAILY_EXCEEDED,
        'severity' => StepFlag::SEVERITY_HIGH,
        'status' => StepFlag::STATUS_PENDING,
        'details' => ['total_steps' => 65000],
    ]);

    // Non-admin receives 403 FORBIDDEN
    Sanctum::actingAs($regularUser);
    $this->getJson('/api/v1/admin/step-flags')
        ->assertStatus(403)
        ->assertJsonPath('code', 'FORBIDDEN');

    // Admin filters flags by status, severity, and user
    Sanctum::actingAs($admin);
    $this->getJson("/api/v1/admin/step-flags?status=pending&severity=high&user={$regularUser->id}")
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $flag->id);

    // Approve releases held steps & dispatches StepsSynced again
    $this->postJson("/api/v1/admin/step-flags/{$flag->id}/approve")
        ->assertOk()
        ->assertJsonPath('data.status', StepFlag::STATUS_APPROVED)
        ->assertJsonPath('data.reviewed_by', $admin->id);

    expect($step->fresh()->validation_status)->toBe(DailyStep::VALIDATION_CLEAN)
        ->and($step->fresh()->is_validated)->toBeTrue();

    Event::assertDispatched(StepsSynced::class, fn (StepsSynced $e) =>
        $e->user->id === $regularUser->id && $e->date === '2026-12-20' && $e->steps === 65000
    );

    // Reject updates flag & daily_steps to rejected
    $flag2 = StepFlag::create([
        'user_id' => $regularUser->id,
        'date' => '2026-12-20',
        'reason' => StepFlag::REASON_RATE_EXCEEDED,
        'severity' => StepFlag::SEVERITY_HIGH,
        'status' => StepFlag::STATUS_PENDING,
    ]);
    $this->postJson("/api/v1/admin/step-flags/{$flag2->id}/reject")
        ->assertOk()
        ->assertJsonPath('data.status', StepFlag::STATUS_REJECTED);
    expect($step->fresh()->validation_status)->toBe(DailyStep::VALIDATION_REJECTED);

    // Admin manually toggles leaderboard exclusion
    $this->postJson("/api/v1/admin/users/{$regularUser->id}/exclusion", ['excluded' => true])
        ->assertOk()
        ->assertJsonPath('data.leaderboard_excluded', true);
    expect($regularUser->fresh()->leaderboard_excluded)->toBeTrue();
});
