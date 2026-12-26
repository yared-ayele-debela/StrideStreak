<?php

use App\Events\ChallengeStandingsUpdated;
use App\Events\ChallengeWon;
use App\Jobs\CloseFinishedChallenges;
use App\Jobs\SendFcmNotification;
use App\Models\AppNotification;
use App\Models\Challenge;
use App\Models\ChallengeDailyStep;
use App\Models\ChallengeParticipant;
use App\Models\DailyStep;
use App\Models\DeviceToken;
use App\Models\Follow;
use App\Models\User;
use App\Services\BlockService;
use App\Services\ChallengeService;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Laravel\Sanctum\Sanctum;

it('enforces friend-only invites, participant limits (duel=2, group<=10), and block exclusions', function () {
    $creator = User::factory()->create();
    $stranger = User::factory()->create();
    $blockedFriend = User::factory()->create();
    $friends = User::factory()->count(10)->create();

    foreach ($friends as $f) {
        Follow::create(['follower_id' => $creator->id, 'following_id' => $f->id, 'status' => Follow::STATUS_ACCEPTED]);
    }
    Follow::create(['follower_id' => $creator->id, 'following_id' => $blockedFriend->id, 'status' => Follow::STATUS_ACCEPTED]);
    app(BlockService::class)->block($creator, $blockedFriend);

    Sanctum::actingAs($creator);

    // Cannot invite a stranger (not followed)
    $this->postJson('/api/v1/challenges', [
        'name' => 'Stranger Duel',
        'type' => 'duel',
        'duration_days' => 3,
        'friend_ids' => [$stranger->id],
    ])->assertStatus(422)
        ->assertJsonStructure(['errors' => ['friend_ids']]);

    // Cannot invite a blocked user
    $this->postJson('/api/v1/challenges', [
        'name' => 'Blocked Duel',
        'type' => 'duel',
        'duration_days' => 3,
        'friend_ids' => [$blockedFriend->id],
    ])->assertStatus(422)
        ->assertJsonStructure(['errors' => ['friend_ids']]);

    // Duel requires exactly 1 friend (2 total participants)
    $this->postJson('/api/v1/challenges', [
        'name' => 'Too Many Duel',
        'type' => 'duel',
        'duration_days' => 7,
        'friend_ids' => [$friends[0]->id, $friends[1]->id],
    ])->assertStatus(422)
        ->assertJsonStructure(['errors' => ['friend_ids']]);

    // Group allows at most 10 total participants (creator + 9 friends = 10 OK, 10 friends = 11 rejected)
    $this->postJson('/api/v1/challenges', [
        'name' => 'Huge Group',
        'type' => 'group',
        'duration_days' => 7,
        'friend_ids' => $friends->pluck('id')->all(),
    ])->assertStatus(422)
        ->assertJsonStructure(['errors' => ['friend_ids']]);

    $this->postJson('/api/v1/challenges', [
        'name' => 'Max 10 Group',
        'type' => 'group',
        'duration_days' => 14,
        'friend_ids' => $friends->take(9)->pluck('id')->all(),
    ])->assertCreated()
        ->assertJsonPath('data.participants_count', 10);
});

it('handles duel invite/accept/decline, future group start & pre-start invites, cancel rules, and permissions', function () {
    Queue::fake();
    $this->travelTo(CarbonImmutable::parse('2026-12-16 10:00:00', 'UTC'));

    $creator = User::factory()->create(['name' => 'Creator', 'timezone' => 'UTC']);
    $friendA = User::factory()->create(['name' => 'Friend A', 'timezone' => 'UTC']);
    $friendB = User::factory()->create(['name' => 'Friend B', 'timezone' => 'UTC']);
    $outsider = User::factory()->create(['name' => 'Outsider', 'timezone' => 'UTC']);

    Follow::create(['follower_id' => $creator->id, 'following_id' => $friendA->id, 'status' => Follow::STATUS_ACCEPTED]);
    Follow::create(['follower_id' => $creator->id, 'following_id' => $friendB->id, 'status' => Follow::STATUS_ACCEPTED]);

    DeviceToken::factory()->create(['user_id' => $friendA->id, 'token' => 'friend-a-fcm']);
    DeviceToken::factory()->create(['user_id' => $creator->id, 'token' => 'creator-fcm']);

    // 1. Creator creates a 3-day duel -> status pending, start_date null until accepted
    Sanctum::actingAs($creator);
    $duelResp = $this->postJson('/api/v1/challenges', [
        'name' => '3-Day Sprint',
        'type' => 'duel',
        'duration_days' => 3,
        'friend_ids' => [$friendA->id],
    ])->assertCreated()
        ->assertJsonPath('data.status', Challenge::STATUS_PENDING)
        ->assertJsonPath('data.start_date', null);

    $duelId = $duelResp->json('data.id');
    Queue::assertPushedOn('notifications', SendFcmNotification::class, fn (SendFcmNotification $j) => $j->token === 'friend-a-fcm');

    // Outsider cannot view the challenge -> 403
    Sanctum::actingAs($outsider);
    $this->getJson("/api/v1/challenges/{$duelId}")->assertStatus(403);

    // Friend A sees it under ?status=invites and accepts -> becomes active starting today
    Sanctum::actingAs($friendA);
    $this->getJson('/api/v1/challenges?status=invites')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $duelId);

    $this->postJson("/api/v1/challenges/{$duelId}/accept")
        ->assertOk()
        ->assertJsonPath('data.status', Challenge::STATUS_ACTIVE)
        ->assertJsonPath('data.start_date', '2026-12-16')
        ->assertJsonPath('data.end_date', '2026-12-18');

    // Creator can no longer cancel once active and another participant has accepted
    Sanctum::actingAs($creator);
    $this->postJson("/api/v1/challenges/{$duelId}/cancel")
        ->assertStatus(422);

    // 2. Creator creates a future group challenge -> pending, can invite before start, can cancel before start
    $groupResp = $this->postJson('/api/v1/challenges', [
        'name' => 'Weekend Crew',
        'type' => 'group',
        'duration_days' => 7,
        'start_date' => '2026-12-19',
        'friend_ids' => [$friendA->id],
    ])->assertCreated()
        ->assertJsonPath('data.status', Challenge::STATUS_PENDING)
        ->assertJsonPath('data.start_date', '2026-12-19')
        ->assertJsonPath('data.end_date', '2026-12-25');

    $groupId = $groupResp->json('data.id');

    $this->postJson("/api/v1/challenges/{$groupId}/invite", [
        'friend_ids' => [$friendB->id],
    ])->assertOk()
        ->assertJsonPath('data.participants_count', 3);

    // Non-creator cannot cancel -> 403
    Sanctum::actingAs($friendA);
    $this->postJson("/api/v1/challenges/{$groupId}/cancel")->assertStatus(403);

    // Creator CAN cancel pending group challenge
    Sanctum::actingAs($creator);
    $this->postJson("/api/v1/challenges/{$groupId}/cancel")
        ->assertOk()
        ->assertJsonPath('data.status', Challenge::STATUS_CANCELLED);

    // 3. Declining a pending duel cancels the duel
    $declineDuelId = $this->postJson('/api/v1/challenges', [
        'name' => 'Declined Duel',
        'type' => 'duel',
        'duration_days' => 3,
        'friend_ids' => [$friendB->id],
    ])->assertCreated()->json('data.id');

    Sanctum::actingAs($friendB);
    $this->postJson("/api/v1/challenges/{$declineDuelId}/decline")
        ->assertOk()
        ->assertJsonPath('data.status', Challenge::STATUS_CANCELLED);
});

it('expires unaccepted invitations after 48 hours and cancels pending duels', function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-16 10:00:00', 'UTC'));

    $creator = User::factory()->create();
    $friend = User::factory()->create();
    Follow::create(['follower_id' => $creator->id, 'following_id' => $friend->id, 'status' => Follow::STATUS_ACCEPTED]);

    Sanctum::actingAs($creator);
    $duelId = $this->postJson('/api/v1/challenges', [
        'name' => 'Expiring Duel',
        'type' => 'duel',
        'duration_days' => 3,
        'friend_ids' => [$friend->id],
    ])->assertCreated()->json('data.id');

    // Travel 49 hours into the future -> invite is expired
    $this->travelTo(CarbonImmutable::parse('2026-12-18 11:00:00', 'UTC'));

    // Friend cannot accept expired invite -> 422, invite marked declined, duel cancelled
    Sanctum::actingAs($friend);
    $this->postJson("/api/v1/challenges/{$duelId}/accept")
        ->assertStatus(422);

    expect(Challenge::find($duelId)->status)->toBe(Challenge::STATUS_CANCELLED)
        ->and(ChallengeParticipant::where('challenge_id', $duelId)->where('user_id', $friend->id)->value('status'))
        ->toBe(ChallengeParticipant::STATUS_DECLINED);

    // Also verify scheduled command expires stale invites automatically
    $this->travelTo(CarbonImmutable::parse('2026-12-19 10:00:00', 'UTC'));
    Sanctum::actingAs($creator);
    $duel2Id = $this->postJson('/api/v1/challenges', [
        'name' => 'Auto Expire Duel',
        'type' => 'duel',
        'duration_days' => 3,
        'friend_ids' => [$friend->id],
    ])->assertCreated()->json('data.id');

    $this->travelTo(CarbonImmutable::parse('2026-12-21 11:00:00', 'UTC'));
    $this->artisan('challenges:process')->assertExitCode(0);

    expect(Challenge::find($duel2Id)->status)->toBe(Challenge::STATUS_CANCELLED)
        ->and(ChallengeParticipant::where('challenge_id', $duel2Id)->where('user_id', $friend->id)->value('status'))
        ->toBe(ChallengeParticipant::STATUS_DECLINED);
});

it('counts only validated steps inside the active window via StepsSynced, broadcasts Reverb updates, populates GET /home, and serves share + /c/{code}', function () {
    Event::fake([ChallengeStandingsUpdated::class]);
    $this->travelTo(CarbonImmutable::parse('2026-12-16 14:00:00', 'UTC'));

    $alice = User::factory()->create(['name' => 'Alice', 'timezone' => 'UTC']);
    $bob = User::factory()->create(['name' => 'Bob', 'timezone' => 'UTC']);
    Follow::create(['follower_id' => $alice->id, 'following_id' => $bob->id, 'status' => Follow::STATUS_ACCEPTED]);

    // Pre-existing steps BEFORE the challenge window -> must NOT count
    DailyStep::create([
        'user_id' => $alice->id,
        'date' => '2026-12-14',
        'steps' => 20000,
        'is_validated' => true,
        'is_manual' => false,
        'validation_status' => DailyStep::VALIDATION_CLEAN,
    ]);

    Sanctum::actingAs($alice);
    $challengeId = $this->postJson('/api/v1/challenges', [
        'name' => 'Midweek Battle',
        'type' => 'duel',
        'duration_days' => 3,
        'friend_ids' => [$bob->id],
    ])->assertCreated()->json('data.id');

    Sanctum::actingAs($bob);
    $this->postJson("/api/v1/challenges/{$challengeId}/accept")->assertOk();

    // Alice syncs 9,500 validated steps on day 1 (2026-12-16)
    Sanctum::actingAs($alice);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-16',
        'total_steps' => 9500,
        'source' => 'health_connect',
    ])->assertOk();

    // Advance to day 2 (2026-12-17): Alice syncs 5,000 MANUAL steps -> must NOT count
    $this->travelTo(CarbonImmutable::parse('2026-12-17 10:00:00', 'UTC'));
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-17',
        'total_steps' => 5000,
        'source' => 'health_connect',
        'is_manual' => true,
    ])->assertOk();

    // Bob syncs 6,000 validated steps on day 2 (today)
    Sanctum::actingAs($bob);
    $this->postJson('/api/v1/steps/sync', [
        'date' => '2026-12-17',
        'total_steps' => 6000,
        'source' => 'health_connect',
    ])->assertOk();

    Event::assertDispatched(ChallengeStandingsUpdated::class, fn (ChallengeStandingsUpdated $e) =>
        $e->challengeId === $challengeId && $e->leaderId === $alice->id
    );

    // Detail endpoint includes total_steps, today_steps, days_breakdown, leader_id, time_left_seconds
    Sanctum::actingAs($alice);
    $detail = $this->getJson("/api/v1/challenges/{$challengeId}")
        ->assertOk()
        ->assertJsonPath('data.leader_id', $alice->id)
        ->assertJsonPath('data.participants.0.user_id', $alice->id)
        ->assertJsonPath('data.participants.0.total_steps', 9500)
        ->assertJsonPath('data.participants.0.today_steps', 0)
        ->assertJsonPath('data.participants.1.user_id', $bob->id)
        ->assertJsonPath('data.participants.1.total_steps', 6000)
        ->assertJsonPath('data.participants.1.today_steps', 6000)
        ->assertJsonCount(3, 'data.days_breakdown');

    expect($detail->json('data.time_left_seconds'))->toBeGreaterThan(0)
        ->and(ChallengeDailyStep::where('challenge_id', $challengeId)->where('user_id', $alice->id)->sum('steps'))->toBe(9500);

    // GET /home fills active_challenge
    $this->getJson('/api/v1/home')
        ->assertOk()
        ->assertJsonPath('data.active_challenge.id', $challengeId)
        ->assertJsonPath('data.active_challenge.my_steps', 9500)
        ->assertJsonPath('data.active_challenge.my_rank', 1)
        ->assertJsonPath('data.active_challenge.leader_id', $alice->id)
        ->assertJsonPath('data.active_challenge.opponent.id', $bob->id);

    // Share endpoint + public /c/{code} WhatsApp landing route
    $share = $this->getJson("/api/v1/challenges/{$challengeId}/share")
        ->assertOk()
        ->assertJsonPath('data.deep_link', "stridestreak://challenge/{$challengeId}");

    $code = $share->json('data.code');
    expect($share->json('data.share_url'))->toEndWith("/c/{$code}");

    $this->getJson("/c/{$code}")
        ->assertOk()
        ->assertJsonPath('data.id', $challengeId)
        ->assertJsonPath('data.name', 'Midweek Battle')
        ->assertJsonPath('data.deep_link', "stridestreak://challenge/{$challengeId}");

    $this->get("/c/{$code}?redirect=1")
        ->assertRedirect("stridestreak://challenge/{$challengeId}");
});

it('completes finished challenges idempotently, determines winner & tie, fires ChallengeWon badge event, and queues pushes to everyone', function () {
    Queue::fake();
    $this->travelTo(CarbonImmutable::parse('2026-12-20 01:00:00', 'UTC'));

    $alice = User::factory()->create(['name' => 'Alice Winner']);
    $bob = User::factory()->create(['name' => 'Bob Runner']);
    $carol = User::factory()->create(['name' => 'Carol Tie']);
    $dave = User::factory()->create(['name' => 'Dave Tie']);

    DeviceToken::factory()->create(['user_id' => $alice->id, 'token' => 'alice-fcm']);
    DeviceToken::factory()->create(['user_id' => $bob->id, 'token' => 'bob-fcm']);
    DeviceToken::factory()->create(['user_id' => $carol->id, 'token' => 'carol-fcm']);
    DeviceToken::factory()->create(['user_id' => $dave->id, 'token' => 'dave-fcm']);

    // Challenge 1: Clear winner (Alice 15k vs Bob 10k)
    $winChallenge = Challenge::create([
        'creator_id' => $alice->id,
        'name' => 'Winner Dash',
        'type' => Challenge::TYPE_DUEL,
        'duration_days' => 3,
        'start_date' => '2026-12-17',
        'end_date' => '2026-12-19',
        'status' => Challenge::STATUS_ACTIVE,
    ]);
    ChallengeParticipant::create(['challenge_id' => $winChallenge->id, 'user_id' => $alice->id, 'status' => 'accepted', 'total_steps' => 15000, 'joined_at' => now()]);
    ChallengeParticipant::create(['challenge_id' => $winChallenge->id, 'user_id' => $bob->id, 'status' => 'accepted', 'total_steps' => 10000, 'joined_at' => now()]);
    DailyStep::create(['user_id' => $alice->id, 'date' => '2026-12-18', 'steps' => 15000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);
    DailyStep::create(['user_id' => $bob->id, 'date' => '2026-12-18', 'steps' => 10000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);

    // Challenge 2: Exact tie (Carol 8k vs Dave 8k)
    $tieChallenge = Challenge::create([
        'creator_id' => $carol->id,
        'name' => 'Tie Dash',
        'type' => Challenge::TYPE_DUEL,
        'duration_days' => 3,
        'start_date' => '2026-12-17',
        'end_date' => '2026-12-19',
        'status' => Challenge::STATUS_ACTIVE,
    ]);
    ChallengeParticipant::create(['challenge_id' => $tieChallenge->id, 'user_id' => $carol->id, 'status' => 'accepted', 'total_steps' => 8000, 'joined_at' => now()]);
    ChallengeParticipant::create(['challenge_id' => $tieChallenge->id, 'user_id' => $dave->id, 'status' => 'accepted', 'total_steps' => 8000, 'joined_at' => now()]);
    DailyStep::create(['user_id' => $carol->id, 'date' => '2026-12-18', 'steps' => 8000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);
    DailyStep::create(['user_id' => $dave->id, 'date' => '2026-12-18', 'steps' => 8000, 'is_validated' => true, 'is_manual' => false, 'validation_status' => 'clean']);

    $wonEvents = 0;
    Event::listen(ChallengeWon::class, function (ChallengeWon $e) use (&$wonEvents): void {
        $wonEvents++;
    });

    // Run the completion job TWICE -> must be strictly idempotent!
    $service = app(ChallengeService::class);
    (new CloseFinishedChallenges)->handle($service);
    (new CloseFinishedChallenges)->handle($service);

    expect($winChallenge->fresh()->status)->toBe(Challenge::STATUS_COMPLETED)
        ->and($winChallenge->fresh()->winner_id)->toBe($alice->id)
        ->and($winChallenge->fresh()->is_tie)->toBeFalse()
        ->and($tieChallenge->fresh()->status)->toBe(Challenge::STATUS_COMPLETED)
        ->and($tieChallenge->fresh()->winner_id)->toBeNull()
        ->and($tieChallenge->fresh()->is_tie)->toBeTrue()
        ->and($wonEvents)->toBe(1)
        ->and($alice->fresh()->badges)->toContain('challenge_winner');

    // Push + DB notification sent once to EVERY participant (4 total across both challenges)
    expect(AppNotification::where('type', AppNotification::TYPE_CHALLENGE_COMPLETED)->count())->toBe(4);
    Queue::assertPushedOn('notifications', SendFcmNotification::class);
    expect(
        collect(Queue::pushed(SendFcmNotification::class))
            ->filter(fn (SendFcmNotification $j) => ($j->data['type'] ?? null) === AppNotification::TYPE_CHALLENGE_COMPLETED)
            ->count()
    )->toBe(4);

    // Completed challenge shows under ?status=past
    Sanctum::actingAs($alice);
    $this->getJson('/api/v1/challenges?status=past')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $winChallenge->id)
        ->assertJsonPath('data.0.status', Challenge::STATUS_COMPLETED);
});
