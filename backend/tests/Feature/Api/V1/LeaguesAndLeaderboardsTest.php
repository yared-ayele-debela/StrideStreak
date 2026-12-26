<?php

use App\Events\LeagueRankUpdated;
use App\Jobs\FinalizeLeagues;
use App\Jobs\SendFcmNotification;
use App\Jobs\SnapshotLeagueRanksJob;
use App\Models\AppNotification;
use App\Models\DailyStep;
use App\Models\DeviceToken;
use App\Models\Follow;
use App\Models\League;
use App\Models\LeagueMember;
use App\Models\LeagueTier;
use App\Models\User;
use App\Services\BlockService;
use App\Services\LeagueService;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Laravel\Sanctum\Sanctum;

it('joins a user only once they reach 1,000 validated steps, ignoring manual/held steps, and prefers similar-activity groups', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-16 14:00:00', 'UTC')); // Wednesday

    $bronze = LeagueTier::bronze();
    $service = app(LeagueService::class);
    [$start, $end] = $service->currentWeek();

    // Create two open Bronze groups with very different average activity
    $lowGroup = League::create([
        'tier_id' => $bronze->id,
        'tier' => $bronze->name,
        'week_start' => $start->toDateString(),
        'week_end' => $end->toDateString(),
        'group_number' => 1,
    ]);
    LeagueMember::create(['league_id' => $lowGroup->id, 'user_id' => User::factory()->create()->id, 'weekly_steps' => 2000]);

    $highGroup = League::create([
        'tier_id' => $bronze->id,
        'tier' => $bronze->name,
        'week_start' => $start->toDateString(),
        'week_end' => $end->toDateString(),
        'group_number' => 2,
    ]);
    LeagueMember::create(['league_id' => $highGroup->id, 'user_id' => User::factory()->create()->id, 'weekly_steps' => 18000]);

    $walker = User::factory()->create(['timezone' => 'UTC']);
    Sanctum::actingAs($walker);

    // 1. 900 validated steps -> NOT joined yet
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-16',
        'total_steps' => 900,
        'source' => 'health_connect',
    ])->assertOk();

    $this->getJson('/api/v1/league/current')
        ->assertOk()
        ->assertJsonPath('data', null)
        ->assertJsonPath('meta.joined', false)
        ->assertJsonPath('meta.steps_remaining_to_join', 100);

    // 2. Manual steps (5,000) do NOT count toward joining or weekly_steps
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-15',
        'total_steps' => 5000,
        'source' => 'health_connect',
        'is_manual' => true,
    ])->assertOk();

    expect(LeagueMember::where('user_id', $walker->id)->exists())->toBeFalse();

    // 3. Validated 16,000 steps -> joins the high-activity group (closer to 18k than 2k)!
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-16',
        'total_steps' => 16000,
        'source' => 'health_connect',
    ])->assertOk();

    $membership = LeagueMember::where('user_id', $walker->id)->first();
    expect($membership)->not->toBeNull()
        ->and($membership->league_id)->toBe($highGroup->id)
        ->and($membership->weekly_steps)->toBe(16000);
});

it('handles promotion/demotion edge cases (small leagues, Bronze/Diamond bounds, earlier-reach tie-breaks, inactive demotion) and is idempotent', function () {
    Queue::fake();

    $this->travelTo(CarbonImmutable::parse('2026-12-20 23:59:00', 'UTC')); // Sunday
    $service = app(LeagueService::class);
    [$start, $end] = $service->currentWeek();

    $gold = LeagueTier::byKeyOrName('gold');
    $platinum = LeagueTier::byKeyOrName('platinum');
    $silver = LeagueTier::byKeyOrName('silver');
    $diamond = LeagueTier::byKeyOrName('diamond');
    $bronze = LeagueTier::byKeyOrName('bronze');

    // Small Gold league with 6 active members + 1 inactive (0 steps) + tie between ranks 1 & 2
    $goldLeague = League::create([
        'tier_id' => $gold->id,
        'week_start' => $start->toDateString(),
        'week_end' => $end->toDateString(),
    ]);

    $earlierWinner = User::factory()->create(['current_tier_id' => $gold->id]);
    $laterTied = User::factory()->create(['current_tier_id' => $gold->id]);
    $third = User::factory()->create(['current_tier_id' => $gold->id]);
    $fourth = User::factory()->create(['current_tier_id' => $gold->id]);
    $fifth = User::factory()->create(['current_tier_id' => $gold->id]);
    $sixth = User::factory()->create(['current_tier_id' => $gold->id]);
    $inactive = User::factory()->create(['current_tier_id' => $gold->id]);

    DeviceToken::factory()->create(['user_id' => $earlierWinner->id, 'token' => 'winner-fcm']);

    // Both have 15,000 steps; $earlierWinner reached it 2 hours earlier -> must rank #1
    $mLater = LeagueMember::create([
        'league_id' => $goldLeague->id,
        'user_id' => $laterTied->id,
        'weekly_steps' => 15000,
        'score_reached_at' => now()->subHour(),
    ]);
    $mEarlier = LeagueMember::create([
        'league_id' => $goldLeague->id,
        'user_id' => $earlierWinner->id,
        'weekly_steps' => 15000,
        'score_reached_at' => now()->subHours(3),
    ]);
    $mThird = LeagueMember::create(['league_id' => $goldLeague->id, 'user_id' => $third->id, 'weekly_steps' => 12000, 'score_reached_at' => now()]);
    $mFourth = LeagueMember::create(['league_id' => $goldLeague->id, 'user_id' => $fourth->id, 'weekly_steps' => 9000, 'score_reached_at' => now()]);
    $mFifth = LeagueMember::create(['league_id' => $goldLeague->id, 'user_id' => $fifth->id, 'weekly_steps' => 6000, 'score_reached_at' => now()]);
    $mSixth = LeagueMember::create(['league_id' => $goldLeague->id, 'user_id' => $sixth->id, 'weekly_steps' => 3000, 'score_reached_at' => now()]);
    $mInactive = LeagueMember::create(['league_id' => $goldLeague->id, 'user_id' => $inactive->id, 'weekly_steps' => 0]);

    // Diamond league: top member stays Diamond (cannot promote higher)
    $diamondLeague = League::create([
        'tier_id' => $diamond->id,
        'week_start' => $start->toDateString(),
        'week_end' => $end->toDateString(),
    ]);
    $diamondChamp = User::factory()->create(['current_tier_id' => $diamond->id]);
    $mDiamondChamp = LeagueMember::create(['league_id' => $diamondLeague->id, 'user_id' => $diamondChamp->id, 'weekly_steps' => 40000]);

    // Bronze league: bottom member stays Bronze (cannot demote below Bronze)
    $bronzeLeague = League::create([
        'tier_id' => $bronze->id,
        'week_start' => $start->toDateString(),
        'week_end' => $end->toDateString(),
    ]);
    $bronzeTop = User::factory()->create(['current_tier_id' => $bronze->id]);
    $bronzeBottom = User::factory()->create(['current_tier_id' => $bronze->id]);
    LeagueMember::create(['league_id' => $bronzeLeague->id, 'user_id' => $bronzeTop->id, 'weekly_steps' => 8000]);
    $mBronzeBottom = LeagueMember::create(['league_id' => $bronzeLeague->id, 'user_id' => $bronzeBottom->id, 'weekly_steps' => 1500]);

    // Run closing job TWICE to prove strict idempotency
    (new FinalizeLeagues)->handle($service);
    (new FinalizeLeagues)->handle($service);

    expect($mEarlier->fresh()->final_rank)->toBe(1)
        ->and($mLater->fresh()->final_rank)->toBe(2)
        ->and($mEarlier->fresh()->result)->toBe(LeagueMember::RESULT_PROMOTED)
        ->and($mThird->fresh()->result)->toBe(LeagueMember::RESULT_PROMOTED)
        ->and($mFourth->fresh()->result)->toBe(LeagueMember::RESULT_DEMOTED)
        ->and($mInactive->fresh()->result)->toBe(LeagueMember::RESULT_DEMOTED)
        ->and($earlierWinner->fresh()->current_tier_id)->toBe($platinum->id)
        ->and($inactive->fresh()->current_tier_id)->toBe($silver->id)
        ->and($mDiamondChamp->fresh()->result)->toBe(LeagueMember::RESULT_STAYED)
        ->and($diamondChamp->fresh()->current_tier_id)->toBe($diamond->id)
        ->and($mBronzeBottom->fresh()->result)->toBe(LeagueMember::RESULT_STAYED)
        ->and($bronzeBottom->fresh()->current_tier_id)->toBe($bronze->id)
        // Inactive user is NOT carried forward into any new open league
        ->and(LeagueMember::where('user_id', $inactive->id)->count())->toBe(1);

    // Push + stored notification fired exactly once (idempotent second run sent nothing)
    expect(AppNotification::where('user_id', $earlierWinner->id)->where('type', AppNotification::TYPE_LEAGUE_RESULT)->count())->toBe(1);
    Queue::assertPushedOn('notifications', SendFcmNotification::class);
    expect(
        collect(Queue::pushed(SendFcmNotification::class))
            ->filter(fn (SendFcmNotification $j) => ($j->data['type'] ?? null) === AppNotification::TYPE_LEAGUE_RESULT)
            ->count()
    )->toBe(1);

    // End-of-week result dialog endpoints: latest unseen -> mark seen -> null
    Sanctum::actingAs($earlierWinner);
    $this->getJson('/api/v1/league/result/latest')
        ->assertOk()
        ->assertJsonPath('data.id', $mEarlier->id)
        ->assertJsonPath('data.final_rank', 1)
        ->assertJsonPath('data.result', 'promoted')
        ->assertJsonPath('data.new_tier.key', 'platinum');

    $this->postJson("/api/v1/league/result/{$mEarlier->id}/seen")->assertOk();

    $this->getJson('/api/v1/league/result/latest')
        ->assertOk()
        ->assertJsonPath('data', null);

    $this->getJson('/api/v1/league/history')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.result', 'promoted');
});

it('hides shadow-excluded users from others while showing themselves, tracks hourly rank_change, and throttles Reverb broadcasts', function () {
    Event::fake([LeagueRankUpdated::class]);
    $this->travelTo(CarbonImmutable::parse('2026-12-16 15:00:00', 'UTC'));

    $service = app(LeagueService::class);
    [$start, $end] = $service->currentWeek();
    $bronze = LeagueTier::bronze();

    $league = League::create([
        'tier_id' => $bronze->id,
        'week_start' => $start->toDateString(),
        'week_end' => $end->toDateString(),
    ]);

    $legitA = User::factory()->create(['timezone' => 'UTC']);
    $legitB = User::factory()->create(['timezone' => 'UTC']);
    $excluded = User::factory()->create(['timezone' => 'UTC', 'leaderboard_excluded' => true]);

    LeagueMember::create(['league_id' => $league->id, 'user_id' => $legitA->id, 'weekly_steps' => 5000]);
    LeagueMember::create(['league_id' => $league->id, 'user_id' => $legitB->id, 'weekly_steps' => 8000]);
    LeagueMember::create(['league_id' => $league->id, 'user_id' => $excluded->id, 'weekly_steps' => 50000]);

    // Snapshot hourly ranks: legitB=#1, legitA=#2
    (new SnapshotLeagueRanksJob)->handle($service);

    // legitA syncs 10,000 steps -> overtakes legitB (#2 -> #1 => rank_change = +1)
    Sanctum::actingAs($legitA);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-16',
        'total_steps' => 10000,
        'source' => 'health_connect',
    ])->assertOk();

    // Second rapid sync within 10s -> broadcast throttled to 1 total!
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-16',
        'total_steps' => 11000,
        'source' => 'health_connect',
    ])->assertOk();

    Event::assertDispatchedTimes(LeagueRankUpdated::class, 1);

    // legitA does NOT see shadow-excluded user in GET /league/current
    $legitView = $this->getJson('/api/v1/league/current')
        ->assertOk()
        ->assertJsonPath('data.my_rank', 1)
        ->assertJsonCount(2, 'data.members')
        ->assertJsonPath('data.members.0.rank_change', 1);

    $visibleIds = collect($legitView->json('data.members'))->pluck('user.id')->all();
    expect($visibleIds)->not->toContain($excluded->id);

    // Excluded user STILL sees themselves in their own GET /league/current
    Sanctum::actingAs($excluded);
    $excludedView = $this->getJson('/api/v1/league/current')
        ->assertOk()
        ->assertJsonCount(3, 'data.members');
    expect(collect($excludedView->json('data.members'))->pluck('user.id')->all())->toContain($excluded->id);
});

it('serves accurate friends and cached global leaderboards using validated steps only', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-16 14:00:00', 'UTC'));

    $me = User::factory()->create(['username' => 'me_walker', 'timezone' => 'UTC']);
    $friend = User::factory()->create(['username' => 'friend_walker', 'timezone' => 'UTC']);
    $stranger = User::factory()->create(['username' => 'stranger_top', 'timezone' => 'UTC']);
    $excluded = User::factory()->create(['username' => 'shadow_cheater', 'timezone' => 'UTC', 'leaderboard_excluded' => true]);
    $blocked = User::factory()->create(['username' => 'blocked_user', 'timezone' => 'UTC']);

    Follow::create(['follower_id' => $me->id, 'following_id' => $friend->id, 'status' => Follow::STATUS_ACCEPTED]);
    app(BlockService::class)->block($me, $blocked);

    // Validated steps
    DailyStep::create(['user_id' => $me->id, 'date' => '2026-12-16', 'steps' => 7000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);
    // Held steps for $me -> MUST NOT count
    DailyStep::create(['user_id' => $me->id, 'date' => '2026-12-15', 'steps' => 50000, 'is_validated' => false, 'is_manual' => false, 'validation_status' => 'held']);
    DailyStep::create(['user_id' => $friend->id, 'date' => '2026-12-16', 'steps' => 11000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);
    DailyStep::create(['user_id' => $stranger->id, 'date' => '2026-12-16', 'steps' => 25000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);
    DailyStep::create(['user_id' => $excluded->id, 'date' => '2026-12-16', 'steps' => 55000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);
    DailyStep::create(['user_id' => $blocked->id, 'date' => '2026-12-16', 'steps' => 30000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);

    Sanctum::actingAs($me);

    // Friends leaderboard: friend (#1, 11k), me (#2, 7k — held 50k excluded!)
    $this->getJson('/api/v1/leaderboard/friends?period=week')
        ->assertOk()
        ->assertJsonPath('data.my_rank', 2)
        ->assertJsonCount(2, 'data.entries')
        ->assertJsonPath('data.entries.0.user.id', $friend->id)
        ->assertJsonPath('data.entries.0.steps', 11000)
        ->assertJsonPath('data.entries.1.user.id', $me->id)
        ->assertJsonPath('data.entries.1.steps', 7000);

    // Global leaderboard: excludes shadow-excluded AND blocked users; stranger (#1), friend (#2), me (#3)
    $global = $this->getJson('/api/v1/leaderboard/global?period=week')
        ->assertOk()
        ->assertJsonPath('data.my_steps', 7000)
        ->assertJsonPath('data.entries.0.user.id', $stranger->id);

    $globalIds = collect($global->json('data.entries'))->pluck('user.id')->all();
    expect($globalIds)->not->toContain($excluded->id)
        ->and($globalIds)->not->toContain($blocked->id)
        ->and($globalIds)->toContain($stranger->id, $friend->id, $me->id);
});
