<?php

use App\Events\CheerReceived;
use App\Jobs\SendBatchedNotificationJob;
use App\Jobs\SendFcmNotification;
use App\Models\AppNotification;
use App\Models\DailyStep;
use App\Models\DeviceToken;
use App\Models\Follow;
use App\Models\NotificationSetting;
use App\Models\Post;
use App\Models\Streak;
use App\Models\User;
use App\Services\BlockService;
use App\Services\NotificationService;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Laravel\Sanctum\Sanctum;

it('enforces once-per-day-per-target cheers, blocks blocked users, broadcasts CheerReceived, and batches multiple cheers into one push', function () {
    Event::fake([CheerReceived::class]);
    Queue::fake();
    $this->travelTo(CarbonImmutable::parse('2026-12-20 12:00:00', 'UTC'));

    $recipient = User::factory()->create(['name' => 'Alex']);
    $sara = User::factory()->create(['name' => 'Sara']);
    $liam = User::factory()->create(['name' => 'Liam']);
    $blocked = User::factory()->create(['name' => 'Blocked']);
    Streak::create(['user_id' => $recipient->id, 'current' => 15, 'longest' => 15]);
    DeviceToken::factory()->create(['user_id' => $recipient->id, 'token' => 'alex-fcm']);
    app(BlockService::class)->block($recipient, $blocked);

    $post = Post::factory()->create(['user_id' => $recipient->id]);

    // Blocked user cannot cheer -> 404
    Sanctum::actingAs($blocked);
    $this->postJson("/api/v1/users/{$recipient->id}/cheers", ['type' => 'fire'])
        ->assertStatus(404);

    // Sara cheers recipient's profile (streak snapshot = 15)
    Sanctum::actingAs($sara);
    $this->postJson("/api/v1/users/{$recipient->id}/cheers", ['type' => 'fire'])
        ->assertCreated()
        ->assertJsonPath('data.streak_days', 15);

    // Second profile cheer from Sara same day -> 409 Conflict
    $this->postJson("/api/v1/users/{$recipient->id}/cheers", ['type' => 'clap'])
        ->assertStatus(409)
        ->assertJsonPath('code', 'CONFLICT');

    // Sara CAN still cheer a specific post on the same day (different target)
    $this->postJson("/api/v1/users/{$recipient->id}/cheers", [
        'type' => 'muscle',
        'post_id' => $post->id,
    ])->assertCreated();

    // Liam also cheers recipient's profile -> debounced into the SAME single batched job!
    Sanctum::actingAs($liam);
    $this->postJson("/api/v1/users/{$recipient->id}/cheers", ['type' => 'heart'])
        ->assertCreated();

    Event::assertDispatched(CheerReceived::class, 3);

    // Only ONE batched push job queued for the profile group_key (plus one for the post group_key)
    $profileGroupKey = "cheer:{$recipient->id}:profile:2026-12-20";
    Queue::assertPushedOn('notifications', SendBatchedNotificationJob::class, fn (SendBatchedNotificationJob $j) =>
        $j->groupKey === $profileGroupKey
    );
    expect(
        collect(Queue::pushed(SendBatchedNotificationJob::class))
            ->filter(fn (SendBatchedNotificationJob $j) => $j->groupKey === $profileGroupKey)
            ->count()
    )->toBe(1);

    // Run the batched notification job -> produces ONE FCM push summarizing both cheerers
    $job = new SendBatchedNotificationJob(
        userId: $recipient->id,
        type: AppNotification::TYPE_CHEER,
        groupKey: $profileGroupKey,
        windowStartIso: now()->utc()->subMinute()->toIso8601String(),
    );
    $job->handle(app(NotificationService::class));

    Queue::assertPushed(SendFcmNotification::class, 1);
    Queue::assertPushedOn('notifications', SendFcmNotification::class, fn (SendFcmNotification $j) =>
        $j->token === 'alex-fcm'
        && $j->body === 'Liam and 1 other cheered your 15-day streak!'
    );

    // Recipient checks received cheers (grouped by day & target), unread count, and marks read
    Sanctum::actingAs($recipient);
    $this->getJson('/api/v1/cheers/unread-count')
        ->assertOk()
        ->assertJsonPath('data.unread_count', 3);

    $this->getJson('/api/v1/cheers/received')
        ->assertOk()
        ->assertJsonCount(2, 'data'); // 2 target groups: profile (2 cheers) + post (1 cheer)

    $this->postJson('/api/v1/cheers/mark-read')
        ->assertOk()
        ->assertJsonPath('data.marked_read', 3)
        ->assertJsonPath('data.unread_count', 0);
});

it('serves sectioned notifications inbox, respects notification_settings, enforces 10/day push cap, and serves friends/walking-now', function () {
    Queue::fake();
    $this->travelTo(CarbonImmutable::parse('2026-12-20 15:00:00', 'UTC'));

    $user = User::factory()->create(['timezone' => 'UTC']);
    $friend = User::factory()->create(['name' => 'Active Friend', 'timezone' => 'UTC']);
    $staleFriend = User::factory()->create(['name' => 'Stale Friend', 'timezone' => 'UTC']);
    DeviceToken::factory()->create(['user_id' => $user->id, 'token' => 'user-fcm']);

    Follow::create(['follower_id' => $user->id, 'following_id' => $friend->id, 'status' => Follow::STATUS_ACCEPTED]);
    Follow::create(['follower_id' => $user->id, 'following_id' => $staleFriend->id, 'status' => Follow::STATUS_ACCEPTED]);

    // Today notification + 3-days-ago notification (this_week)
    $todayNotif = AppNotification::create([
        'user_id' => $user->id,
        'type' => AppNotification::TYPE_FOLLOWER,
        'title' => 'New follower',
        'body' => 'Today',
        'created_at' => now()->utc(),
    ]);
    $weekNotif = AppNotification::create([
        'user_id' => $user->id,
        'type' => AppNotification::TYPE_BADGE_EARNED,
        'title' => 'Badge',
        'body' => 'Three days ago',
    ]);
    $weekNotif->forceFill(['created_at' => now()->utc()->subDays(3)])->saveQuietly();

    Sanctum::actingAs($user);

    // Inbox grouping with section field + unread count + mark read + read-all + delete
    $this->getJson('/api/v1/notifications/unread-count')
        ->assertOk()
        ->assertJsonPath('data.unread_count', 2);

    $this->getJson('/api/v1/notifications')
        ->assertOk()
        ->assertJsonPath('data.0.section', 'today')
        ->assertJsonPath('data.1.section', 'this_week');

    $this->postJson("/api/v1/notifications/{$todayNotif->id}/read")
        ->assertOk()
        ->assertJsonPath('data.read', true);

    $this->getJson('/api/v1/notifications/unread-count')
        ->assertOk()
        ->assertJsonPath('data.unread_count', 1);

    $this->postJson('/api/v1/notifications/read-all')
        ->assertOk()
        ->assertJsonPath('data.unread_count', 0);

    $this->deleteJson("/api/v1/notifications/{$weekNotif->id}")->assertNoContent();

    // Notification settings GET / PATCH -> disabling follows prevents push while still storing notification
    $this->getJson('/api/v1/me/notification-settings')
        ->assertOk()
        ->assertJsonPath('data.follows', true)
        ->assertJsonPath('data.reminder_time', '20:00');

    $this->patchJson('/api/v1/me/notification-settings', [
        'follows' => false,
        'reminder_time' => '21:00',
    ])->assertOk()
        ->assertJsonPath('data.follows', false)
        ->assertJsonPath('data.reminder_time', '21:00');

    $svc = app(NotificationService::class);
    $svc->notify($user->fresh(), AppNotification::TYPE_FOLLOWER, [], true, $friend, 'New follower', 'Followed you');
    Queue::assertNotPushed(SendFcmNotification::class);

    // Daily push cap of 10/day (11th regular push suppressed; streak_at_risk is exempt!)
    for ($i = 0; $i < 12; $i++) {
        $svc->notify($user->fresh(), AppNotification::TYPE_POST_COMMENT, [], true, $friend, 'Comment', "Msg {$i}");
    }
    Queue::assertPushed(SendFcmNotification::class, 10);

    $svc->notify($user->fresh(), AppNotification::TYPE_STREAK_AT_RISK, [], true, null, 'Streak at risk!', 'Walk now!');
    Queue::assertPushed(SendFcmNotification::class, 11);

    // Friends walking now (last 30 minutes) + populated in GET /home
    DailyStep::create([
        'user_id' => $friend->id,
        'date' => '2026-12-20',
        'steps' => 3200,
        'synced_at' => now()->utc()->subMinutes(10),
    ]);
    DailyStep::create([
        'user_id' => $staleFriend->id,
        'date' => '2026-12-20',
        'steps' => 4500,
        'synced_at' => now()->utc()->subMinutes(45),
    ]);

    $this->getJson('/api/v1/friends/walking-now')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.user_id', $friend->id);

    $this->getJson('/api/v1/home')
        ->assertOk()
        ->assertJsonCount(1, 'data.friends_walking_now')
        ->assertJsonPath('data.friends_walking_now.0.user_id', $friend->id);
});
