<?php

use App\Events\GoalReached;
use App\Events\StreakMilestoneReached;
use App\Jobs\SendFcmNotification;
use App\Models\DailyStep;
use App\Models\DeviceToken;
use App\Models\Streak;
use App\Models\StreakDay;
use App\Models\StreakFreeze;
use App\Models\User;
use App\Services\HomeSummaryService;
use App\Services\StreakService;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Kreait\Firebase\Contract\Messaging;
use Kreait\Firebase\Exception\Messaging\NotFound;
use Kreait\Firebase\Messaging\CloudMessage;
use Laravel\Sanctum\Sanctum;

it('processes met, frozen, and missed days idempotently and enforces max 2 earned freezes', function () {
    $user = User::factory()->create(['daily_goal' => 8000, 'timezone' => 'UTC']);
    $service = app(StreakService::class);

    // Build a 21-day consecutive streak -> earns freezes at day 7 and 14, capped at 2 on day 21
    for ($d = 1; $d <= 21; $d++) {
        $date = sprintf('2026-05-%02d', $d);
        DailyStep::create(['user_id' => $user->id, 'date' => $date, 'steps' => 8500, 'source' => 'health_connect']);
        $service->processDay($user, $date);
    }

    $streak = $user->fresh()->streak;
    expect($streak->current)->toBe(21)
        ->and($streak->longest)->toBe(21)
        ->and($streak->last_processed_date->toDateString())->toBe('2026-05-21')
        ->and(StreakFreeze::where('user_id', $user->id)->whereNull('used_on')->count())->toBe(2)
        ->and(StreakFreeze::where('user_id', $user->id)->pluck('earned_for_streak')->all())->toBe([7, 14]);

    // Idempotent: re-processing day 21 does NOT increment current or add a freeze
    $service->processDay($user, '2026-05-21');
    expect($user->fresh()->streak->current)->toBe(21)
        ->and(StreakFreeze::where('user_id', $user->id)->count())->toBe(2);

    // Day 22 missed -> consumes 1 freeze, status = frozen, streak continues at 21
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-05-22', 'steps' => 1500, 'source' => 'health_connect']);
    $service->processDay($user, '2026-05-22');
    // Re-running day 22 is idempotent (must NOT consume the second freeze)
    $service->processDay($user, '2026-05-22');

    expect($user->fresh()->streak->current)->toBe(21)
        ->and(StreakFreeze::where('user_id', $user->id)->whereNull('used_on')->count())->toBe(1)
        ->and(StreakDay::where('user_id', $user->id)->where('date', '2026-05-22')->value('status'))->toBe(StreakDay::STATUS_FROZEN);

    // Day 23 met -> streak continues from 21 to 22!
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-05-23', 'steps' => 9200, 'source' => 'health_connect']);
    $service->processDay($user, '2026-05-23');
    expect($user->fresh()->streak->current)->toBe(22)
        ->and($user->fresh()->streak->longest)->toBe(22);

    // Consume last freeze on Day 24, then miss Day 25 -> resets current to 0, longest remains 22
    $service->processDay($user, '2026-05-24');
    expect($user->fresh()->streak->current)->toBe(22)
        ->and(StreakFreeze::where('user_id', $user->id)->whereNull('used_on')->count())->toBe(0);

    $service->processDay($user, '2026-05-25');
    expect($user->fresh()->streak->current)->toBe(0)
        ->and($user->fresh()->streak->longest)->toBe(22)
        ->and(StreakDay::where('user_id', $user->id)->where('date', '2026-05-25')->value('status'))->toBe(StreakDay::STATUS_MISSED);
});

it('fires GoalReached and StreakMilestoneReached exactly once on today sync and midnight finalization', function () {
    Event::fake([GoalReached::class, StreakMilestoneReached::class]);

    $this->travelTo(CarbonImmutable::parse('2026-12-20 15:00:00', 'UTC'));
    $user = User::factory()->create(['daily_goal' => 8000, 'timezone' => 'UTC']);
    $service = app(StreakService::class);

    // Establish 6 prior consecutive days (Dec 14..Dec 19)
    for ($d = 14; $d <= 19; $d++) {
        $date = sprintf('2026-12-%02d', $d);
        DailyStep::create(['user_id' => $user->id, 'date' => $date, 'steps' => 8500, 'source' => 'healthkit']);
        $service->processDay($user, $date);
    }

    Event::fake([GoalReached::class, StreakMilestoneReached::class]);

    Sanctum::actingAs($user);

    // First sync crosses 8,000 -> provisionally marks today as met (day 7!), fires both events ONCE
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 8200,
        'source' => 'healthkit',
    ])->assertOk();

    // Second sync later today with more steps -> must NOT double-increment or re-fire events
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 11400,
        'source' => 'healthkit',
    ])->assertOk();

    // Midnight finalization converts provisional -> finalized without double-counting
    $service->processDay($user, '2026-12-20');

    expect($user->fresh()->streak->current)->toBe(7)
        ->and(StreakDay::where('user_id', $user->id)->where('date', '2026-12-20')->first())
        ->status->toBe(StreakDay::STATUS_MET)
        ->is_provisional->toBeFalse();

    Event::assertDispatchedTimes(GoalReached::class, 1);
    Event::assertDispatchedTimes(StreakMilestoneReached::class, 1);
    Event::assertDispatched(StreakMilestoneReached::class, fn (StreakMilestoneReached $e) =>
        $e->user->id === $user->id && $e->milestone === 7 && $e->date === '2026-12-20'
    );
});

it('safely re-evaluates backfilled days and refunds a freeze when a frozen day later meets goal', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-20 12:00:00', 'UTC'));
    $user = User::factory()->create(['daily_goal' => 8000, 'timezone' => 'UTC']);
    $service = app(StreakService::class);

    StreakFreeze::create(['user_id' => $user->id, 'earned_at' => now()->subDays(5), 'earned_for_streak' => 7]);
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-12-18', 'steps' => 9000, 'source' => 'health_connect']);
    $service->processDay($user, '2026-12-18');

    // Dec 19 had 0 steps at midnight -> consumed the freeze
    $service->processDay($user, '2026-12-19');
    expect(StreakFreeze::where('user_id', $user->id)->whereNull('used_on')->count())->toBe(0)
        ->and($user->fresh()->streak->current)->toBe(1);

    // User syncs backfill for Dec 19 on Dec 20 -> Dec 19 becomes met, freeze refunded, current becomes 2!
    Sanctum::actingAs($user);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-19',
        'total_steps' => 9100,
        'source' => 'health_connect',
    ])->assertOk();

    expect(StreakDay::where('user_id', $user->id)->where('date', '2026-12-19')->value('status'))
        ->toBe(StreakDay::STATUS_MET)
        ->and(StreakFreeze::where('user_id', $user->id)->whereNull('used_on')->count())->toBe(1)
        ->and($user->fresh()->streak->current)->toBe(2);
});

it('handles midnight processing across timezones and DST spring-forward transitions', function () {
    // 2026-03-08 05:00 UTC:
    //  - America/New_York is 00:00 EST (midnight) -> should finalize 2026-03-07
    //  - America/Havana springs forward 00:00 -> 01:00 CDT at 05:00 UTC -> should ALSO finalize 2026-03-07!
    //  - Asia/Tokyo is 14:00 JST -> should NOT be finalized
    $this->travelTo(CarbonImmutable::parse('2026-03-08 05:00:00', 'UTC'));

    $nyUser = User::factory()->create(['timezone' => 'America/New_York', 'daily_goal' => 8000]);
    $havanaUser = User::factory()->create(['timezone' => 'America/Havana', 'daily_goal' => 8000]);
    $tokyoUser = User::factory()->create(['timezone' => 'Asia/Tokyo', 'daily_goal' => 8000]);

    foreach ([$nyUser, $havanaUser, $tokyoUser] as $u) {
        DailyStep::create(['user_id' => $u->id, 'date' => '2026-03-07', 'steps' => 8500, 'source' => 'healthkit']);
    }

    Artisan::call('streaks:process-midnight');

    expect($nyUser->fresh()->streak?->current)->toBe(1)
        ->and($havanaUser->fresh()->streak?->current)->toBe(1)
        ->and($tokyoUser->fresh()->streak)->toBeNull();
});

it('queues streak-at-risk pushes once per day at 20:00 user-local, skips opted-out users, and prunes invalid FCM tokens', function () {
    Queue::fake();

    // 2026-12-20 17:00 UTC == 20:00 in Africa/Addis_Ababa (UTC+3)
    $this->travelTo(CarbonImmutable::parse('2026-12-20 17:00:00', 'UTC'));

    $eligible = User::factory()->create([
        'timezone' => 'Africa/Addis_Ababa',
        'daily_goal' => 8000,
        'notifications_enabled' => true,
    ]);
    Streak::create(['user_id' => $eligible->id, 'current' => 12, 'longest' => 12]);
    DailyStep::create(['user_id' => $eligible->id, 'date' => '2026-12-20', 'steps' => 5700, 'source' => 'health_connect']);
    DeviceToken::factory()->create(['user_id' => $eligible->id, 'token' => 'valid-fcm-token-1', 'platform' => 'android']);

    // Opted-out user -> skipped
    $optedOut = User::factory()->create([
        'timezone' => 'Africa/Addis_Ababa',
        'daily_goal' => 8000,
        'notifications_enabled' => false,
    ]);
    Streak::create(['user_id' => $optedOut->id, 'current' => 10, 'longest' => 10]);
    DeviceToken::factory()->create(['user_id' => $optedOut->id, 'token' => 'opted-out-token', 'platform' => 'ios']);

    // Zero-streak user -> skipped
    $zeroStreak = User::factory()->create([
        'timezone' => 'Africa/Addis_Ababa',
        'daily_goal' => 8000,
        'notifications_enabled' => true,
    ]);
    Streak::create(['user_id' => $zeroStreak->id, 'current' => 0, 'longest' => 4]);
    DeviceToken::factory()->create(['user_id' => $zeroStreak->id, 'token' => 'zero-streak-token', 'platform' => 'ios']);

    // Run command twice -> must queue only ONCE for $eligible on the "notifications" queue
    Artisan::call('streaks:send-at-risk-pushes');
    Artisan::call('streaks:send-at-risk-pushes');

    Queue::assertPushedOn('notifications', SendFcmNotification::class, function (SendFcmNotification $job) {
        return $job->token === 'valid-fcm-token-1'
            && $job->body === "You're 2,300 steps from keeping your 12-day streak!";
    });
    Queue::assertPushed(SendFcmNotification::class, 1);

    // Mock Firebase Messaging: valid send succeeds, unregistered token (NotFound) is removed from device_tokens
    $messaging = Mockery::mock(Messaging::class);
    $messaging->shouldReceive('send')
        ->once()
        ->with(Mockery::type(CloudMessage::class))
        ->andReturn(['name' => 'projects/stridestreak/messages/1']);

    $validJob = new SendFcmNotification('valid-fcm-token-1', 'Streak at risk!', 'Test body');
    $validJob->handle($messaging);
    expect(DeviceToken::where('token', 'valid-fcm-token-1')->exists())->toBeTrue();

    $staleToken = DeviceToken::factory()->create(['user_id' => $eligible->id, 'token' => 'stale-fcm-token-999']);
    $failingMessaging = Mockery::mock(Messaging::class);
    $failingMessaging->shouldReceive('send')
        ->once()
        ->andThrow(new NotFound('Requested entity was not found.'));

    $staleJob = new SendFcmNotification($staleToken->token, 'Streak at risk!', 'Test body');
    $staleJob->handle($failingMessaging);
    expect(DeviceToken::where('token', 'stale-fcm-token-999')->exists())->toBeFalse();
});

it('returns /streak details and /home aggregated summary with 30s caching invalidated on StepsSynced', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-20 19:30:00', 'UTC'));
    $user = User::factory()->create([
        'name' => 'Sara Walker',
        'username' => 'sara_walks',
        'timezone' => 'UTC',
        'daily_goal' => 8000,
    ]);
    $service = app(StreakService::class);

    // Seed 3 prior met days + 1 unused freeze
    StreakFreeze::create(['user_id' => $user->id, 'earned_at' => now()->subDays(10), 'earned_for_streak' => 7]);
    foreach (['2026-12-17', '2026-12-18', '2026-12-19'] as $date) {
        DailyStep::create(['user_id' => $user->id, 'date' => $date, 'steps' => 8500, 'source' => 'health_connect']);
        $service->processDay($user, $date);
    }
    DailyStep::create([
        'user_id' => $user->id,
        'date' => '2026-12-20',
        'steps' => 5000,
        'distance_m' => 3800,
        'calories' => 220,
        'active_minutes' => 42,
        'source' => 'health_connect',
    ]);

    Sanctum::actingAs($user);

    // GET /api/v1/streak?month=2026-12
    $this->getJson('/api/v1/streak?month=2026-12')
        ->assertOk()
        ->assertJsonPath('data.current', 3)
        ->assertJsonPath('data.longest', 3)
        ->assertJsonPath('data.total_steps', 30500)
        ->assertJsonPath('data.freezes_available', 1)
        ->assertJsonPath('data.next_milestone.target', 7)
        ->assertJsonPath('data.next_milestone.remaining', 4)
        ->assertJsonPath('data.month', '2026-12')
        ->assertJsonCount(31, 'data.history')
        ->assertJsonCount(1, 'data.freeze_history');

    // GET /api/v1/home (evening 19:30, goal not met, streak > 0 -> streak_at_risk = true)
    $this->getJson('/api/v1/home')
        ->assertOk()
        ->assertJsonPath('data.user.username', 'sara_walks')
        ->assertJsonPath('data.today.steps', 5000)
        ->assertJsonPath('data.today.goal', 8000)
        ->assertJsonPath('data.today.remaining_steps', 3000)
        ->assertJsonPath('data.today.distance_m', 3800)
        ->assertJsonPath('data.today.calories', 220)
        ->assertJsonPath('data.today.active_minutes', 42)
        ->assertJsonPath('data.streak.current', 3)
        ->assertJsonPath('data.freezes_available', 1)
        ->assertJsonPath('data.streak_at_risk', true)
        ->assertJsonPath('data.active_challenge', null)
        ->assertJsonPath('data.friends_walking_now', [])
        ->assertJsonCount(7, 'data.week_strip');

    // Confirm Home summary is cached in Cache store
    expect(Cache::has(app(HomeSummaryService::class)->cacheKey($user)))->toBeTrue();

    // Syncing steps to 8,500 invalidates Home cache, marks today met -> streak = 4, streak_at_risk = false
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-20',
        'total_steps' => 8500,
        'distance_m' => 6400,
        'calories' => 380,
        'active_minutes' => 76,
        'source' => 'health_connect',
    ])->assertOk();

    $this->getJson('/api/v1/home')
        ->assertOk()
        ->assertJsonPath('data.today.steps', 8500)
        ->assertJsonPath('data.today.remaining_steps', 0)
        ->assertJsonPath('data.streak.current', 4)
        ->assertJsonPath('data.streak_at_risk', false);
});
