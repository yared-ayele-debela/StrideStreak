<?php

use App\Models\AdminAuditLog;
use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\League;
use App\Models\LeagueMember;
use App\Models\LeagueTier;
use App\Models\Post;
use App\Models\StepFlag;
use App\Models\Streak;
use App\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;

it('returns healthy status from GET /health with security headers', function () {
    $this->getJson('/health')
        ->assertOk()
        ->assertJsonPath('status', 'ok')
        ->assertJsonPath('checks.database.ok', true)
        ->assertJsonPath('checks.cache.ok', true)
        ->assertHeader('X-Content-Type-Options', 'nosniff')
        ->assertHeader('X-Frame-Options', 'DENY')
        ->assertHeader('Referrer-Policy', 'no-referrer');
});

it('enforces payload size limits, rotates Sanctum 30-day tokens via /auth/refresh, and logs admin audit actions', function () {
    $admin = User::factory()->create(['is_admin' => true]);
    $user = User::factory()->create(['is_admin' => false]);

    // 30-day token expiration configured (43,200 minutes)
    expect(config('sanctum.expiration'))->toBe(43200);

    // Token refresh rotates token and revokes old token
    $initialToken = $user->createToken('ios-app')->plainTextToken;
    $refreshResp = $this->withToken($initialToken)
        ->postJson('/api/v1/auth/refresh')
        ->assertOk()
        ->assertJsonPath('expires_in_minutes', 43200)
        ->assertHeader('Cache-Control', 'no-store, private');

    expect($refreshResp->json('token'))->not->toBe($initialToken)
        ->and($user->tokens()->count())->toBe(1);

    // Oversized JSON payload (>1 MB) rejected with 413
    $this->withToken($refreshResp->json('token'))
        ->postJson('/api/v1/posts', ['caption' => str_repeat('a', 1_100_000)])
        ->assertStatus(413)
        ->assertJsonPath('code', 'PAYLOAD_TOO_LARGE');

    // Admin actions record audit trail in admin_audit_logs
    $flag = StepFlag::create([
        'user_id' => $user->id,
        'date' => '2026-12-20',
        'reason' => 'max_steps_per_day',
        'severity' => 'high',
        'status' => StepFlag::STATUS_PENDING,
        'details' => [],
    ]);
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-12-20', 'steps' => 12000, 'is_validated' => false, 'validation_status' => 'held']);

    $this->app['auth']->forgetGuards();
    Sanctum::actingAs($admin);

    $this->postJson("/api/v1/admin/step-flags/{$flag->id}/approve")->assertOk();
    $this->postJson("/api/v1/admin/users/{$user->id}/exclusion", ['excluded' => true])->assertOk();

    expect(AdminAuditLog::where('admin_id', $admin->id)->where('action', 'step_flag.approved')->exists())->toBeTrue()
        ->and(AdminAuditLog::where('admin_id', $admin->id)->where('action', 'user.exclusion_updated')->exists())->toBeTrue();
});

it('executes hot endpoints with Model::preventLazyLoading enabled and uses indexes on core queries', function () {
    $viewer = User::factory()->create(['username' => 'lazy_viewer', 'timezone' => 'UTC']);
    $peer = User::factory()->create(['username' => 'lazy_peer', 'name' => 'Lazy Peer', 'timezone' => 'UTC', 'is_private' => false]);

    Follow::create(['follower_id' => $viewer->id, 'following_id' => $peer->id, 'status' => Follow::STATUS_ACCEPTED]);
    Streak::create(['user_id' => $viewer->id, 'current' => 4, 'longest' => 6]);
    Streak::create(['user_id' => $peer->id, 'current' => 8, 'longest' => 10]);
    Post::factory()->count(3)->create(['user_id' => $peer->id, 'visibility' => Post::VISIBILITY_PUBLIC]);

    $bronze = LeagueTier::bronze();
    $weekStart = now()->utc()->startOfWeek(\Carbon\CarbonImmutable::MONDAY);
    $league = League::create(['tier_id' => $bronze->id, 'week_start' => $weekStart->toDateString(), 'week_end' => $weekStart->addDays(6)->toDateString()]);
    LeagueMember::create(['league_id' => $league->id, 'user_id' => $viewer->id, 'weekly_steps' => 5000]);
    LeagueMember::create(['league_id' => $league->id, 'user_id' => $peer->id, 'weekly_steps' => 7000]);

    Sanctum::actingAs($viewer);

    Model::preventLazyLoading(true);

    try {
        $this->getJson('/api/v1/home')->assertOk();
        $this->getJson('/api/v1/feed?tab=following')->assertOk();
        $this->getJson('/api/v1/feed?tab=discover')->assertOk();
        $this->getJson('/api/v1/users/search?q=lazy')->assertOk();
        $this->getJson('/api/v1/league/current')->assertOk();
        $this->getJson('/api/v1/badges')->assertOk();
        $this->getJson('/api/v1/notifications')->assertOk();
    } finally {
        Model::preventLazyLoading(false);
    }

    // Verify EXPLAIN plans use indexes on core hot queries (steps sync, search, feed, leagues)
    $driver = DB::getDriverName();
    if ($driver === 'sqlite') {
        $stepPlan = collect(DB::select('EXPLAIN QUERY PLAN SELECT * FROM daily_steps WHERE user_id = ? AND date = ?', [$viewer->id, '2026-12-20']))
            ->pluck('detail')->implode(' ');
        $leaguePlan = collect(DB::select("EXPLAIN QUERY PLAN SELECT * FROM leagues WHERE status = 'active' AND week_start = ?", [$weekStart->toDateString()]))
            ->pluck('detail')->implode(' ');
        $globalLbPlan = collect(DB::select("EXPLAIN QUERY PLAN SELECT users.id, SUM(daily_steps.steps) as total_steps FROM daily_steps INNER JOIN users ON users.id = daily_steps.user_id WHERE users.leaderboard_excluded = 0 AND users.deleted_at IS NULL AND daily_steps.date BETWEEN '2026-12-14' AND '2026-12-20' AND daily_steps.is_validated = 1 AND daily_steps.is_manual = 0 GROUP BY users.id"))
            ->pluck('detail')->implode(' ');

        expect($stepPlan)->toContain('USING INDEX')
            ->and($leaguePlan)->toContain('USING INDEX')
            ->and($globalLbPlan)->toContain('COVERING INDEX');
    }
});

it('caches streak overview & global leaderboard in cache with invalidation on StepsSynced, and reads league rankings from Redis ZSET when available', function () {
    $user = User::factory()->create(['timezone' => 'UTC', 'daily_goal' => 8000]);
    $peer = User::factory()->create(['timezone' => 'UTC', 'daily_goal' => 8000]);
    $today = now()->utc()->toDateString();
    $month = now()->utc()->format('Y-m');

    DailyStep::create(['user_id' => $peer->id, 'date' => $today, 'steps' => 5000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);

    Sanctum::actingAs($user);

    // 1. Prime Streak & Global Leaderboard caches
    $this->getJson("/api/v1/streak?month={$month}")->assertOk()->assertJsonPath('data.total_steps', 0);
    $this->getJson('/api/v1/leaderboard/global?period=week')->assertOk()->assertJsonPath('data.my_steps', 0);

    $streakCacheKey = app(\App\Services\StreakService::class)->overviewCacheKey($user, $month);
    expect(\Illuminate\Support\Facades\Cache::has($streakCacheKey))->toBeTrue();

    // 2. Sync steps -> invalidates Home, Streak, and Global Leaderboard caches immediately
    $this->postJson('/api/v1/steps/sync', [
        'date' => $today,
        'total_steps' => 9000,
        'source' => 'health_connect',
    ])->assertOk();

    $this->getJson("/api/v1/streak?month={$month}")->assertOk()->assertJsonPath('data.total_steps', 9000);
    $this->getJson('/api/v1/leaderboard/global?period=week')
        ->assertOk()
        ->assertJsonPath('data.my_steps', 9000)
        ->assertJsonPath('data.entries.0.user.id', $user->id);

    // 3. League ranking reads directly from Redis sorted set (ZREVRANGE) when populated
    $bronze = LeagueTier::bronze();
    $weekStart = now()->utc()->startOfWeek(\Carbon\CarbonImmutable::MONDAY);
    $league = League::where('tier_id', $bronze->id)->where('week_start', $weekStart->toDateString())->first()
        ?? League::create(['tier_id' => $bronze->id, 'week_start' => $weekStart->toDateString(), 'week_end' => $weekStart->addDays(6)->toDateString()]);

    LeagueMember::firstOrCreate(['league_id' => $league->id, 'user_id' => $user->id], ['weekly_steps' => 9000]);
    LeagueMember::firstOrCreate(['league_id' => $league->id, 'user_id' => $peer->id], ['weekly_steps' => 5000]);

    \Illuminate\Support\Facades\Redis::shouldReceive('zrevrange')
        ->once()
        ->with("league:{$league->id}:ranking", 0, -1)
        ->andReturn([(string) $peer->id, (string) $user->id]);

    $this->getJson('/api/v1/league/current')
        ->assertOk()
        ->assertJsonPath('data.members.0.user.id', $peer->id)
        ->assertJsonPath('data.members.1.user.id', $user->id);
});
