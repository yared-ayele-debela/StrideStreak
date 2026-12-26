<?php

use App\Jobs\SendFcmNotification;
use App\Models\AppNotification;
use App\Models\DeviceToken;
use App\Models\Follow;
use App\Models\Report;
use App\Models\Streak;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Queue;
use Laravel\Sanctum\Sanctum;

it('handles public and private follow flows, accurate denormalized counters, privacy transitions, and notifications', function () {
    Queue::fake();

    $alice = User::factory()->create(['name' => 'Alice Walker', 'is_private' => false]);
    $bob = User::factory()->create(['name' => 'Bob Public', 'is_private' => false]);
    $carol = User::factory()->create(['name' => 'Carol Private', 'is_private' => true]);

    DeviceToken::factory()->create(['user_id' => $bob->id, 'token' => 'bob-fcm']);
    DeviceToken::factory()->create(['user_id' => $carol->id, 'token' => 'carol-fcm']);
    DeviceToken::factory()->create(['user_id' => $alice->id, 'token' => 'alice-fcm']);

    Sanctum::actingAs($alice);

    // Cannot follow self
    $this->postJson("/api/v1/users/{$alice->id}/follow")
        ->assertStatus(422)
        ->assertJsonPath('code', 'VALIDATION_ERROR');

    // Follow public user Bob -> instant accepted + counters incremented + notification
    $this->postJson("/api/v1/users/{$bob->id}/follow")
        ->assertCreated()
        ->assertJsonPath('data.status', Follow::STATUS_ACCEPTED);

    expect($alice->fresh()->following_count)->toBe(1)
        ->and($bob->fresh()->followers_count)->toBe(1)
        ->and(AppNotification::where('user_id', $bob->id)->where('type', AppNotification::TYPE_NEW_FOLLOWER)->exists())->toBeTrue();

    Queue::assertPushedOn('notifications', SendFcmNotification::class, fn (SendFcmNotification $j) => $j->token === 'bob-fcm');

    // Follow private user Carol -> pending, counters unchanged, follow_request notification sent
    $reqResponse = $this->postJson("/api/v1/users/{$carol->id}/follow")
        ->assertCreated()
        ->assertJsonPath('data.status', Follow::STATUS_PENDING);

    $followRequestId = $reqResponse->json('data.id');
    expect($alice->fresh()->following_count)->toBe(1)
        ->and($carol->fresh()->followers_count)->toBe(0)
        ->and(AppNotification::where('user_id', $carol->id)->where('type', AppNotification::TYPE_FOLLOW_REQUEST)->exists())->toBeTrue();

    // Private followers list returns 403 to non-follower Alice
    $this->getJson("/api/v1/users/{$carol->id}/followers")
        ->assertStatus(403)
        ->assertJsonPath('code', 'FORBIDDEN');

    // Carol views incoming pending requests and accepts Alice
    Sanctum::actingAs($carol);
    $this->getJson('/api/v1/follow-requests')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $followRequestId);

    $this->postJson("/api/v1/follow-requests/{$followRequestId}/accept")
        ->assertOk()
        ->assertJsonPath('data.status', Follow::STATUS_ACCEPTED);

    expect($alice->fresh()->following_count)->toBe(2)
        ->and($carol->fresh()->followers_count)->toBe(1)
        ->and(AppNotification::where('user_id', $alice->id)->where('type', AppNotification::TYPE_FOLLOW_REQUEST_ACCEPTED)->exists())->toBeTrue();

    // Now Alice IS an accepted follower -> can view Carol's followers list
    Sanctum::actingAs($alice);
    $this->getJson("/api/v1/users/{$carol->id}/followers")
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $alice->id);

    // Bob requests to follow private Carol, then Carol switches Private -> Public => auto-accepted!
    Sanctum::actingAs($bob);
    $this->postJson("/api/v1/users/{$carol->id}/follow")
        ->assertCreated()
        ->assertJsonPath('data.status', Follow::STATUS_PENDING);

    Sanctum::actingAs($carol);
    $this->patchJson('/api/v1/me/privacy', ['is_private' => false])
        ->assertOk()
        ->assertJsonPath('data.is_private', false)
        ->assertJsonPath('meta.auto_accepted_requests', 1);

    expect($carol->fresh()->followers_count)->toBe(2)
        ->and($bob->fresh()->following_count)->toBe(1);

    // Switching back to private keeps existing 2 followers
    $this->patchJson('/api/v1/me/privacy', ['is_private' => true])
        ->assertOk()
        ->assertJsonPath('data.followers_count', 2);

    // Unfollow decrements counters accurately
    Sanctum::actingAs($alice);
    $this->deleteJson("/api/v1/users/{$bob->id}/follow")
        ->assertNoContent();
    expect($alice->fresh()->following_count)->toBe(1)
        ->and($bob->fresh()->followers_count)->toBe(0);
});

it('cascades blocks across both follow directions, counters, search, and profiles', function () {
    $alice = User::factory()->create(['username' => 'alice_walk', 'name' => 'Alice']);
    $bob = User::factory()->create(['username' => 'bob_walk', 'name' => 'Bob']);

    // Mutual follow
    Sanctum::actingAs($alice);
    $this->postJson("/api/v1/users/{$bob->id}/follow")->assertCreated();
    Sanctum::actingAs($bob);
    $this->postJson("/api/v1/users/{$alice->id}/follow")->assertCreated();

    expect($alice->fresh()->followers_count)->toBe(1)
        ->and($alice->fresh()->following_count)->toBe(1)
        ->and($bob->fresh()->followers_count)->toBe(1)
        ->and($bob->fresh()->following_count)->toBe(1);

    // Alice blocks Bob -> removes follows in BOTH directions and resets counters to 0
    Sanctum::actingAs($alice);
    $this->postJson("/api/v1/users/{$bob->id}/block")->assertCreated();

    expect(Follow::count())->toBe(0)
        ->and($alice->fresh()->followers_count)->toBe(0)
        ->and($alice->fresh()->following_count)->toBe(0)
        ->and($bob->fresh()->followers_count)->toBe(0)
        ->and($bob->fresh()->following_count)->toBe(0);

    // Bob is listed in Alice's blocked users
    $this->getJson('/api/v1/me/blocked')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $bob->id);

    // Hidden from each other everywhere (profile 404, follow 404, search excluded)
    $this->getJson("/api/v1/users/{$bob->id}")->assertStatus(404);
    $this->getJson('/api/v1/users/search?q=bob')->assertOk()->assertJsonCount(0, 'data');

    Sanctum::actingAs($bob);
    $this->getJson("/api/v1/users/{$alice->id}")->assertStatus(404);
    $this->postJson("/api/v1/users/{$alice->id}/follow")->assertStatus(404);
    $this->getJson('/api/v1/users/search?q=alice')->assertOk()->assertJsonCount(0, 'data');

    // Unblock restores visibility
    Sanctum::actingAs($alice);
    $this->deleteJson("/api/v1/users/{$bob->id}/block")->assertNoContent();
    $this->getJson("/api/v1/users/{$bob->id}")->assertOk();
});

it('searches with cursor pagination, zero N+1 queries, suggested users, recent searches, and reports', function () {
    $viewer = User::factory()->create(['username' => 'viewer_me', 'name' => 'Viewer']);
    Streak::create(['user_id' => $viewer->id, 'current' => 10, 'longest' => 10]);

    $friend = User::factory()->create(['username' => 'runner_friend', 'name' => 'Runner Friend']);
    $fof = User::factory()->create(['username' => 'fof_strider', 'name' => 'FoF Strider']);

    // Create 12 prefix-matching users with streaks to verify pagination + constant query count (no N+1)
    $matches = [];
    for ($i = 1; $i <= 12; $i++) {
        $u = User::factory()->create([
            'username' => sprintf('strider_%02d', $i),
            'name' => "Strider {$i}",
        ]);
        Streak::create(['user_id' => $u->id, 'current' => 8 + ($i % 5), 'longest' => 12]);
        $matches[] = $u;
    }

    // Viewer follows $friend, and $friend follows $fof (friends-of-friends)
    Sanctum::actingAs($viewer);
    $this->postJson("/api/v1/users/{$friend->id}/follow")->assertCreated();
    Sanctum::actingAs($friend);
    $this->postJson("/api/v1/users/{$fof->id}/follow")->assertCreated();

    Sanctum::actingAs($viewer);

    // Min 2 chars validation
    $this->getJson('/api/v1/users/search?q=s')->assertStatus(422);

    // Search page 1 (per_page=5) with query count check (no N+1 across 5..12 items)
    DB::flushQueryLog();
    DB::enableQueryLog();

    $page1 = $this->getJson('/api/v1/users/search?q=strider&per_page=5')
        ->assertOk()
        ->assertJsonCount(5, 'data')
        ->assertJsonPath('meta.has_more', true)
        ->assertJsonStructure([
            'data' => [
                '*' => ['id', 'name', 'username', 'streak' => ['current', 'longest'], 'follow_status'],
            ],
            'meta' => ['next_cursor', 'has_more'],
        ]);

    $queryCount = count(DB::getQueryLog());
    DB::disableQueryLog();

    // Constant query budget: blocks + users + eager streak + follow_status batch (+ optional last_seen)
    expect($queryCount)->toBeLessThanOrEqual(6);

    // Cursor pagination page 2 returns next distinct 5 records
    $nextCursor = $page1->json('meta.next_cursor');
    $page2 = $this->getJson('/api/v1/users/search?q=strider&per_page=5&cursor='.urlencode($nextCursor))
        ->assertOk()
        ->assertJsonCount(5, 'data');

    $idsPage1 = collect($page1->json('data'))->pluck('id')->all();
    $idsPage2 = collect($page2->json('data'))->pluck('id')->all();
    expect(array_intersect($idsPage1, $idsPage2))->toBe([]);

    // Suggested users includes friend-of-friend ($fof) and caps at max 20
    $suggested = $this->getJson('/api/v1/users/suggested')
        ->assertOk();
    $suggestedIds = collect($suggested->json('data'))->pluck('id')->all();
    expect($suggestedIds)->toContain($fof->id)
        ->and($suggestedIds)->not->toContain($viewer->id)
        ->and($suggestedIds)->not->toContain($friend->id)
        ->and(count($suggestedIds))->toBeLessThanOrEqual(20);

    // Recent searches CRUD
    $savedSearch = $this->postJson('/api/v1/me/recent-searches', [
        'searched_user_id' => $matches[0]->id,
    ])->assertCreated();
    $searchId = $savedSearch->json('data.id');

    $this->getJson('/api/v1/me/recent-searches')
        ->assertOk()
        ->assertJsonCount(1, 'data');

    $this->deleteJson("/api/v1/me/recent-searches/{$searchId}")->assertNoContent();
    $this->postJson('/api/v1/me/recent-searches', ['query' => 'marathon'])->assertCreated();
    $this->deleteJson('/api/v1/me/recent-searches')->assertNoContent();
    $this->getJson('/api/v1/me/recent-searches')->assertOk()->assertJsonCount(0, 'data');

    // Report user stored in reports table
    $this->postJson("/api/v1/users/{$matches[0]->id}/report", [
        'reason' => 'cheating',
        'note' => 'Suspicious step totals every hour.',
    ])->assertCreated()
        ->assertJsonPath('data.reason', 'cheating')
        ->assertJsonPath('data.status', Report::STATUS_PENDING);

    expect(Report::where('reporter_id', $viewer->id)->where('reported_user_id', $matches[0]->id)->exists())->toBeTrue();
});
