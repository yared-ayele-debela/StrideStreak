<?php

use App\Events\StepsSynced;
use App\Models\DailyStep;
use App\Models\StepBatch;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Laravel\Sanctum\Sanctum;

it('syncs idempotently, prevents accidental step decreases, allows flagged corrections, and dispatches StepsSynced', function () {
    Event::fake([StepsSynced::class]);

    $this->travelTo(CarbonImmutable::parse('2026-12-20 14:00:00', 'UTC'));
    $user = User::factory()->create(['timezone' => 'UTC', 'daily_goal' => 10000]);
    Sanctum::actingAs($user);

    // 1. Initial sync with hourly batches
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 5400,
        'distance_m' => 4100,
        'calories' => 235,
        'active_minutes' => 48,
        'source' => 'health_connect',
        'is_manual' => false,
        'hourly' => [
            ['hour' => 8, 'steps' => 2100],
            ['hour' => 12, 'steps' => 3300],
        ],
    ])->assertOk()
        ->assertJsonPath('data.date', '2026-12-20')
        ->assertJsonPath('data.steps', 5400)
        ->assertJsonPath('data.distance_m', 4100)
        ->assertJsonPath('data.calories', 235)
        ->assertJsonPath('data.active_minutes', 48)
        ->assertJsonPath('data.source', 'health_connect')
        ->assertJsonPath('data.is_manual', false);

    Event::assertDispatched(StepsSynced::class, fn (StepsSynced $e) =>
        $e->user->id === $user->id
        && $e->date === '2026-12-20'
        && $e->steps === 5400
        && $e->previousSteps === 0
    );

    expect(StepBatch::where('user_id', $user->id)->where('date', '2026-12-20')->count())->toBe(2);

    // 2. Re-sending with a LOWER count does NOT decrease stored steps
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 4900,
        'distance_m' => 3600,
        'source' => 'health_connect',
        'hourly' => [
            ['hour' => 8, 'steps' => 1800],
        ],
    ])->assertOk()
        ->assertJsonPath('data.steps', 5400)
        ->assertJsonPath('data.distance_m', 4100);

    expect(
        StepBatch::where('user_id', $user->id)
            ->where('date', '2026-12-20')
            ->where('hour', 8)
            ->value('steps')
    )->toBe(2100);

    // 3. Re-sending with a HIGHER count updates idempotently in place
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 8200,
        'distance_m' => 6250,
        'calories' => 350,
        'active_minutes' => 74,
        'source' => 'health_connect',
        'hourly' => [
            ['hour' => 8, 'steps' => 2100],
            ['hour' => 12, 'steps' => 3300],
            ['hour' => 17, 'steps' => 2800],
        ],
    ])->assertOk()
        ->assertJsonPath('data.steps', 8200)
        ->assertJsonPath('data.distance_m', 6250);

    expect(DailyStep::where('user_id', $user->id)->count())->toBe(1)
        ->and(StepBatch::where('user_id', $user->id)->count())->toBe(3);

    Event::assertDispatched(StepsSynced::class, fn (StepsSynced $e) =>
        $e->date === '2026-12-20'
        && $e->steps === 8200
        && $e->previousSteps === 5400
    );

    // 4. Explicit correction CAN lower steps
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 7900,
        'distance_m' => 6000,
        'source' => 'health_connect',
        'is_correction' => true,
    ])->assertOk()
        ->assertJsonPath('data.steps', 7900)
        ->assertJsonPath('data.distance_m', 6000);
});

it('uses the user IANA timezone (UTC+3) near midnight for sync and /steps/today', function () {
    // 22:30 UTC on Dec 20 == 01:30 on Dec 21 in Africa/Addis_Ababa (UTC+3)
    $this->travelTo(CarbonImmutable::parse('2026-12-20 22:30:00', 'UTC'));

    $addisUser = User::factory()->create([
        'timezone' => 'Africa/Addis_Ababa',
        'daily_goal' => 10000,
    ]);
    $utcUser = User::factory()->create([
        'timezone' => 'UTC',
        'daily_goal' => 10000,
    ]);

    // UTC+3 user CAN sync 2026-12-21 (it's already past midnight for them)
    Sanctum::actingAs($addisUser);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-21',
        'total_steps' => 2500,
        'distance_m' => 1900,
        'calories' => 110,
        'active_minutes' => 22,
        'source' => 'healthkit',
    ])->assertOk()
        ->assertJsonPath('data.date', '2026-12-21')
        ->assertJsonPath('data.steps', 2500);

    // GET /steps/today reflects UTC+3 local today with goal, remaining, percent
    $this->getJson('/api/v1/steps/today')
        ->assertOk()
        ->assertJsonPath('data.date', '2026-12-21')
        ->assertJsonPath('data.steps', 2500)
        ->assertJsonPath('data.goal', 10000)
        ->assertJsonPath('data.remaining', 7500)
        ->assertJsonPath('data.percent', 25)
        ->assertJsonPath('data.distance', 1900)
        ->assertJsonPath('data.calories', 110)
        ->assertJsonPath('data.active_minutes', 22);

    // UTC+3 user CANNOT sync 2026-12-22 (future)
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-22',
        'total_steps' => 500,
        'source' => 'healthkit',
    ])->assertStatus(422)
        ->assertJsonPath('code', 'VALIDATION_ERROR')
        ->assertJsonStructure(['errors' => ['date']]);

    // UTC user at the exact same instant CANNOT sync 2026-12-21 (still future in UTC)
    Sanctum::actingAs($utcUser);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-21',
        'total_steps' => 500,
        'source' => 'healthkit',
    ])->assertStatus(422)
        ->assertJsonPath('code', 'VALIDATION_ERROR')
        ->assertJsonStructure(['errors' => ['date']]);
});

it('rejects future dates, dates older than 7 days, and backfill arrays exceeding 7 days', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-20 12:00:00', 'UTC'));
    $user = User::factory()->create(['timezone' => 'UTC']);
    Sanctum::actingAs($user);

    // Future date rejected
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-21',
        'total_steps' => 1000,
        'source' => 'pedometer',
    ])->assertStatus(422)
        ->assertJsonStructure(['errors' => ['date']]);

    // Older than 7 days rejected (Dec 12 is 8 days before Dec 20)
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-12',
        'total_steps' => 1000,
        'source' => 'pedometer',
    ])->assertStatus(422)
        ->assertJsonStructure(['errors' => ['date']]);

    // More than 7 days in one backfill array rejected
    $eightDays = [];
    for ($i = 0; $i < 8; $i++) {
        $eightDays[] = [
            'date' => CarbonImmutable::parse('2026-12-20')->subDays($i)->toDateString(),
            'total_steps' => 4000,
            'source' => 'health_connect',
        ];
    }

    $this->postJson('/api/v1/steps/sync', $eightDays)
        ->assertStatus(422)
        ->assertJsonStructure(['errors' => ['days']]);
});

it('syncs a 7-day backfill batch with hourly data in constant queries (no N+1)', function () {
    Event::fake([StepsSynced::class]);

    $this->travelTo(CarbonImmutable::parse('2026-12-20 15:00:00', 'UTC'));
    $user = User::factory()->create(['timezone' => 'UTC', 'daily_goal' => 8000]);
    Sanctum::actingAs($user);

    $payload = [];
    for ($i = 6; $i >= 0; $i--) {
        $date = CarbonImmutable::parse('2026-12-20')->subDays($i)->toDateString();
        $payload[] = [
            'date' => $date,
            'total_steps' => 6000 + ($i * 500),
            'distance_m' => 4500 + ($i * 300),
            'calories' => 280 + ($i * 20),
            'active_minutes' => 50 + ($i * 4),
            'source' => 'health_connect',
            'is_manual' => false,
            'hourly' => [
                ['hour' => 9, 'steps' => 2500],
                ['hour' => 13, 'steps' => 2000],
                ['hour' => 18, 'steps' => 1500 + ($i * 500)],
            ],
        ];
    }

    DB::flushQueryLog();
    DB::enableQueryLog();

    $response = $this->postJson('/api/v1/steps/sync', $payload);

    $queries = DB::getQueryLog();
    DB::disableQueryLog();

    $response->assertOk()->assertJsonCount(7, 'data');

    expect(DailyStep::where('user_id', $user->id)->count())->toBe(7)
        ->and(StepBatch::where('user_id', $user->id)->count())->toBe(21)
        // Constant query count: 2 reads + 2 bulk upserts + 1 final read (plus optional last_seen update)
        ->and(count($queries))->toBeLessThanOrEqual(8);

    Event::assertDispatchedTimes(StepsSynced::class, 7);
});

it('returns contiguous week and month step summaries with accurate totals', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-20 12:00:00', 'UTC'));
    $user = User::factory()->create(['timezone' => 'UTC', 'daily_goal' => 8000]);
    Sanctum::actingAs($user);

    // Seed 3 days in the current week
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-12-14', 'steps' => 9000, 'source' => 'healthkit']);
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-12-17', 'steps' => 4000, 'source' => 'healthkit']);
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-12-20', 'steps' => 8500, 'source' => 'healthkit']);

    // Seed 2 days in November 2026 for month query
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-11-05', 'steps' => 10200, 'source' => 'healthkit']);
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-11-22', 'steps' => 7800, 'source' => 'healthkit']);

    // Week endpoint: 7 contiguous days Dec 14..Dec 20
    $this->getJson('/api/v1/steps/week')
        ->assertOk()
        ->assertJsonPath('data.start_date', '2026-12-14')
        ->assertJsonPath('data.end_date', '2026-12-20')
        ->assertJsonPath('data.total_steps', 21500)
        ->assertJsonPath('data.days_goal_met', 2)
        ->assertJsonCount(7, 'data.days')
        ->assertJsonPath('data.days.0.date', '2026-12-14')
        ->assertJsonPath('data.days.0.steps', 9000)
        ->assertJsonPath('data.days.1.steps', 0)
        ->assertJsonPath('data.days.6.date', '2026-12-20')
        ->assertJsonPath('data.days.6.steps', 8500);

    // Month endpoint: all 30 days of November 2026
    $this->getJson('/api/v1/steps/month?month=2026-11')
        ->assertOk()
        ->assertJsonPath('data.month', '2026-11')
        ->assertJsonPath('data.start_date', '2026-11-01')
        ->assertJsonPath('data.end_date', '2026-11-30')
        ->assertJsonPath('data.total_steps', 18000)
        ->assertJsonPath('data.days_goal_met', 1)
        ->assertJsonCount(30, 'data.days')
        ->assertJsonPath('data.days.4.date', '2026-11-05')
        ->assertJsonPath('data.days.4.steps', 10200);

    // Invalid month format rejected with 422
    $this->getJson('/api/v1/steps/month?month=2026-13')
        ->assertStatus(422)
        ->assertJsonPath('code', 'VALIDATION_ERROR')
        ->assertJsonStructure(['errors' => ['month']]);
});
