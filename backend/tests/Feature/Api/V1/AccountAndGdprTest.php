<?php

use App\Jobs\ExportUserDataJob;
use App\Jobs\PermanentlyDeleteUserJob;
use App\Mail\UserDataExportReadyMail;
use App\Mail\VerifyEmailChangeMail;
use App\Models\AppNotification;
use App\Models\Challenge;
use App\Models\ChallengeParticipant;
use App\Models\Cheer;
use App\Models\DailyStep;
use App\Models\DeviceToken;
use App\Models\EmailChangeRequest;
use App\Models\Follow;
use App\Models\League;
use App\Models\LeagueMember;
use App\Models\LeagueTier;
use App\Models\Post;
use App\Models\Streak;
use App\Models\User;
use App\Models\UserConsent;
use App\Models\Walk;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;

it('changes password with strict rules, confirms email change via mail token, manages sessions, and records legal consent', function () {
    Mail::fake();

    $user = User::factory()->create([
        'email' => 'old@stridestreak.eu',
        'password' => Hash::make('OldPass1234'),
    ]);

    // Create 2 device sessions
    $tokenA = $user->createToken('iPhone 16');
    $tokenB = $user->createToken('Pixel 9');

    $this->withToken($tokenA->plainTextToken)
        ->getJson('/api/v1/me/sessions')
        ->assertOk()
        ->assertJsonCount(2, 'data');

    // Revoke session B
    $this->withToken($tokenA->plainTextToken)
        ->deleteJson("/api/v1/me/sessions/{$tokenB->accessToken->id}")
        ->assertNoContent();

    expect($user->tokens()->count())->toBe(1);

    // Reject weak password and wrong current password
    $this->withToken($tokenA->plainTextToken)
        ->postJson('/api/v1/me/change-password', [
            'current_password' => 'WrongPass1',
            'password' => 'NewPass1234',
            'password_confirmation' => 'NewPass1234',
        ])->assertStatus(422);

    $this->withToken($tokenA->plainTextToken)
        ->postJson('/api/v1/me/change-password', [
            'current_password' => 'OldPass1234',
            'password' => 'weak',
            'password_confirmation' => 'weak',
        ])->assertStatus(422);

    // Valid password change succeeds
    $this->withToken($tokenA->plainTextToken)
        ->postJson('/api/v1/me/change-password', [
            'current_password' => 'OldPass1234',
            'password' => 'NewStrong99',
            'password_confirmation' => 'NewStrong99',
        ])->assertOk();

    expect(Hash::check('NewStrong99', $user->fresh()->password))->toBeTrue();

    // Email change flow: request -> queued VerifyEmailChangeMail -> confirm
    $this->withToken($tokenA->plainTextToken)
        ->postJson('/api/v1/me/change-email', [
            'email' => 'new@stridestreak.eu',
            'current_password' => 'NewStrong99',
        ])->assertStatus(202);

    Mail::assertQueued(VerifyEmailChangeMail::class, fn (VerifyEmailChangeMail $m) =>
        $m->hasTo('new@stridestreak.eu')
    );

    $changeToken = EmailChangeRequest::where('user_id', $user->id)->value('token');
    $this->postJson('/api/v1/me/change-email/confirm', ['token' => $changeToken])
        ->assertOk()
        ->assertJsonPath('data.email', 'new@stridestreak.eu');

    expect($user->fresh()->email)->toBe('new@stridestreak.eu');

    // Legal versions + GDPR consent recording
    $this->getJson('/api/v1/legal/versions')
        ->assertOk()
        ->assertJsonStructure(['data' => ['terms_version', 'privacy_version', 'effective_date']]);

    $this->withToken($tokenA->plainTextToken)
        ->postJson('/api/v1/me/consent', [
            'terms_version' => '1.0.0',
            'privacy_version' => '1.0.0',
        ])->assertCreated();

    expect(UserConsent::where('user_id', $user->id)->exists())->toBeTrue();
});

it('exports user data archive to S3 with a 24h signed URL and notifies via email', function () {
    Storage::fake('s3');
    Mail::fake();
    Queue::fake();

    $user = User::factory()->create(['email' => 'gdpr@stridestreak.eu', 'name' => 'Elena GDPR']);
    DailyStep::create(['user_id' => $user->id, 'date' => '2026-12-20', 'steps' => 8400, 'is_validated' => true]);
    Post::factory()->create(['user_id' => $user->id, 'caption' => 'Exportable post']);
    UserConsent::create(['user_id' => $user->id, 'terms_version' => '1.0.0', 'privacy_version' => '1.0.0', 'accepted_at' => now()]);

    Sanctum::actingAs($user);

    $this->postJson('/api/v1/me/export')
        ->assertStatus(202)
        ->assertJsonPath('data.status', 'queued');

    Queue::assertPushedOn('long', ExportUserDataJob::class, fn (ExportUserDataJob $j) =>
        $j->userId === $user->id
    );

    // Execute the export job synchronously and verify archive contents + email
    (new ExportUserDataJob($user->id))->handle();

    $files = Storage::disk('s3')->allFiles("exports/{$user->id}");
    expect($files)->toHaveCount(1);

    Mail::assertQueued(UserDataExportReadyMail::class, fn (UserDataExportReadyMail $m) =>
        $m->hasTo('gdpr@stridestreak.eu') && str_contains($m->downloadUrl, 'exports/')
    );
});

it('supports 7-day deletion grace period with restoration on login and full idempotent permanent deletion cascade', function () {
    Storage::fake('s3');
    Queue::fake();

    $leaving = User::factory()->create([
        'email' => 'leaving@stridestreak.eu',
        'username' => 'leaving_user',
        'password' => Hash::make('SecretPass123'),
        'avatar_path' => 'avatars/leaving.webp',
        'followers_count' => 1,
        'following_count' => 1,
    ]);
    $friend = User::factory()->create([
        'followers_count' => 1,
        'following_count' => 1,
    ]);

    Storage::disk('s3')->put('avatars/leaving.webp', 'avatar-bytes');
    Storage::disk('s3')->put('posts/leaving-post.webp', 'post-bytes');

    // Seed data across all feature tables
    Follow::create(['follower_id' => $leaving->id, 'following_id' => $friend->id, 'status' => Follow::STATUS_ACCEPTED]);
    Follow::create(['follower_id' => $friend->id, 'following_id' => $leaving->id, 'status' => Follow::STATUS_ACCEPTED]);
    DailyStep::create(['user_id' => $leaving->id, 'date' => '2026-12-20', 'steps' => 9000]);
    Streak::create(['user_id' => $leaving->id, 'current' => 5, 'longest' => 5]);
    Post::factory()->create(['user_id' => $leaving->id, 'image_path' => 'posts/leaving-post.webp']);
    DeviceToken::factory()->create(['user_id' => $leaving->id, 'token' => 'leaving-token']);
    AppNotification::create(['user_id' => $leaving->id, 'type' => 'follower', 'title' => 'Hi', 'body' => 'Hi']);
    Cheer::create(['from_user_id' => $friend->id, 'to_user_id' => $leaving->id, 'type' => 'fire', 'date' => '2026-12-20', 'target_key' => 'profile']);
    Walk::create(['user_id' => $leaving->id, 'started_at' => now()->subHour(), 'ended_at' => now(), 'distance_m' => 1000, 'duration_s' => 600, 'route_polyline' => '_p~iF~ps|U', 'is_valid' => true]);

    $bronze = LeagueTier::bronze();
    $league = League::create(['tier_id' => $bronze->id, 'week_start' => '2026-12-14', 'week_end' => '2026-12-20']);
    LeagueMember::create(['league_id' => $league->id, 'user_id' => $leaving->id, 'weekly_steps' => 9000]);

    $challenge = Challenge::create([
        'creator_id' => $leaving->id,
        'name' => 'Shared Duel',
        'type' => Challenge::TYPE_DUEL,
        'duration_days' => 3,
        'start_date' => '2026-12-18',
        'end_date' => '2026-12-20',
        'status' => Challenge::STATUS_COMPLETED,
        'winner_id' => $friend->id,
    ]);
    ChallengeParticipant::create(['challenge_id' => $challenge->id, 'user_id' => $leaving->id, 'status' => 'accepted', 'total_steps' => 9000, 'joined_at' => now()]);
    ChallengeParticipant::create(['challenge_id' => $challenge->id, 'user_id' => $friend->id, 'status' => 'accepted', 'total_steps' => 12000, 'joined_at' => now()]);

    $token = $leaving->createToken('mobile')->plainTextToken;

    // 1. DELETE /me schedules deletion, revokes tokens, hides user from search & fixes neighbor counters
    $this->withToken($token)
        ->deleteJson('/api/v1/me', ['password' => 'SecretPass123'])
        ->assertOk()
        ->assertJsonPath('data.status', 'pending_deletion')
        ->assertJsonPath('data.grace_period_days', 7);

    expect($leaving->tokens()->count())->toBe(0)
        ->and(User::find($leaving->id))->toBeNull()
        ->and($friend->fresh()->followers_count)->toBe(0)
        ->and($friend->fresh()->following_count)->toBe(0);

    Queue::assertPushedOn('long', PermanentlyDeleteUserJob::class);

    // Hidden from friend's search immediately
    Sanctum::actingAs($friend);
    $this->getJson('/api/v1/users/search?q=leaving')->assertOk()->assertJsonCount(0, 'data');

    // 2. Logging back in during the 7-day grace period cancels deletion and restores account + counters
    $loginResp = $this->postJson('/api/v1/auth/login', [
        'email' => 'leaving@stridestreak.eu',
        'password' => 'SecretPass123',
    ])->assertOk()
        ->assertJsonPath('restored_from_deletion', true);

    expect(User::find($leaving->id))->not->toBeNull()
        ->and($friend->fresh()->followers_count)->toBe(1)
        ->and($friend->fresh()->following_count)->toBe(1);

    // Running PermanentlyDeleteUserJob now is a safe no-op because user restored!
    (new PermanentlyDeleteUserJob($leaving->id, forceImmediate: true))->handle();
    expect(User::find($leaving->id))->not->toBeNull();

    // 3. Request deletion again and travel past 7-day grace period -> full permanent erasure!
    $this->app['auth']->forgetGuards();
    $this->withToken($loginResp->json('token'))
        ->deleteJson('/api/v1/me', ['password' => 'SecretPass123'])
        ->assertOk();

    $this->travel(8)->days();

    // Run job TWICE to prove strict idempotency
    (new PermanentlyDeleteUserJob($leaving->id))->handle();
    (new PermanentlyDeleteUserJob($leaving->id))->handle();

    expect(User::withTrashed()->find($leaving->id))->toBeNull()
        ->and(DailyStep::where('user_id', $leaving->id)->count())->toBe(0)
        ->and(Streak::where('user_id', $leaving->id)->count())->toBe(0)
        ->and(Post::where('user_id', $leaving->id)->count())->toBe(0)
        ->and(Walk::where('user_id', $leaving->id)->count())->toBe(0)
        ->and(LeagueMember::where('user_id', $leaving->id)->count())->toBe(0)
        ->and(DeviceToken::where('user_id', $leaving->id)->count())->toBe(0)
        ->and(Follow::where('follower_id', $leaving->id)->orWhere('following_id', $leaving->id)->count())->toBe(0);

    // S3 avatar & post image deleted
    Storage::disk('s3')->assertMissing('avatars/leaving.webp');
    Storage::disk('s3')->assertMissing('posts/leaving-post.webp');

    // Shared challenge is preserved for $friend with the deleted user displayed as "Deleted user"!
    Sanctum::actingAs($friend);
    $detail = $this->getJson("/api/v1/challenges/{$challenge->id}")
        ->assertOk()
        ->assertJsonPath('data.winner_id', $friend->id);

    $deletedParticipant = collect($detail->json('data.participants'))->firstWhere('user_id', null);
    expect($deletedParticipant)->not->toBeNull()
        ->and($deletedParticipant['user']['name'])->toBe('Deleted user');
});
