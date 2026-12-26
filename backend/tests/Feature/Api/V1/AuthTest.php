<?php

use App\Models\User;
use App\Notifications\QueuedResetPasswordNotification;
use App\Services\GoogleIdTokenVerifier;
use App\Services\GoogleUserProfile;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Facades\RateLimiter;

beforeEach(function () {
    RateLimiter::clear('auth:127.0.0.1|walker@example.com');
    RateLimiter::clear('auth:127.0.0.1|other@example.com');
});

it('registers a user and returns user resource with Sanctum token', function () {
    $response = $this->postJson('/api/v1/auth/register', [
        'name' => 'Maya Chen',
        'email' => 'Maya@Example.com',
        'password' => 'strongpass123',
        'timezone' => 'America/Los_Angeles',
    ]);

    $response->assertCreated()
        ->assertJsonStructure([
            'user' => [
                'id',
                'name',
                'username',
                'email',
                'avatar_path',
                'avatar_url',
                'bio',
                'daily_goal',
                'timezone',
                'is_private',
                'onboarding_completed_at',
                'last_seen_at',
                'created_at',
            ],
            'token',
        ])
        ->assertJsonPath('user.email', 'maya@example.com')
        ->assertJsonPath('user.daily_goal', 8000)
        ->assertJsonPath('user.timezone', 'America/Los_Angeles')
        ->assertJsonPath('user.is_private', false);

    // Token authenticates subsequent /me requests
    $token = $response->json('token');
    $this->withToken($token)
        ->getJson('/api/v1/me')
        ->assertOk()
        ->assertJsonPath('data.email', 'maya@example.com');
});

it('logs in with valid credentials and rejects wrong password with 401 error contract', function () {
    User::factory()->create([
        'email' => 'walker@example.com',
        'password' => Hash::make('secret1234'),
    ]);

    $this->postJson('/api/v1/auth/login', [
        'email' => 'walker@example.com',
        'password' => 'wrong-password',
    ])->assertStatus(401)
        ->assertJson([
            'code' => 'INVALID_CREDENTIALS',
            'errors' => [],
        ]);

    $this->postJson('/api/v1/auth/login', [
        'email' => 'walker@example.com',
        'password' => 'secret1234',
    ])->assertOk()
        ->assertJsonStructure(['user', 'token'])
        ->assertJsonPath('user.email', 'walker@example.com');
});

it('authenticates new and existing users via Google ID token verification', function () {
    $verifier = Mockery::mock(GoogleIdTokenVerifier::class);
    $verifier->shouldReceive('verify')
        ->once()
        ->with('valid-new-google-token')
        ->andReturn(new GoogleUserProfile(
            googleId: 'google-sub-1001',
            email: 'googlewalker@example.com',
            name: 'Google Walker',
            avatarUrl: 'https://lh3.googleusercontent.com/avatar.jpg',
        ));
    $this->app->instance(GoogleIdTokenVerifier::class, $verifier);

    // 1. New Google user created (password is null, is_new_user = true)
    $this->postJson('/api/v1/auth/google', [
        'id_token' => 'valid-new-google-token',
    ])->assertCreated()
        ->assertJsonPath('is_new_user', true)
        ->assertJsonPath('user.email', 'googlewalker@example.com')
        ->assertJsonStructure(['user', 'token', 'is_new_user']);

    $created = User::where('email', 'googlewalker@example.com')->firstOrFail();
    expect($created->password)->toBeNull()
        ->and($created->google_id)->toBe('google-sub-1001');

    // 2. Existing email/password user gets linked (is_new_user = false)
    $existing = User::factory()->create([
        'email' => 'existing@example.com',
        'google_id' => null,
    ]);

    $linkVerifier = Mockery::mock(GoogleIdTokenVerifier::class);
    $linkVerifier->shouldReceive('verify')
        ->once()
        ->with('valid-link-google-token')
        ->andReturn(new GoogleUserProfile(
            googleId: 'google-sub-2002',
            email: 'existing@example.com',
            name: 'Existing User',
        ));
    $this->app->instance(GoogleIdTokenVerifier::class, $linkVerifier);

    $this->postJson('/api/v1/auth/google', [
        'id_token' => 'valid-link-google-token',
    ])->assertOk()
        ->assertJsonPath('is_new_user', false)
        ->assertJsonPath('user.id', $existing->id);

    expect($existing->fresh()->google_id)->toBe('google-sub-2002');

    // 3. Invalid Google ID token returns 401 JSON error
    $badVerifier = Mockery::mock(GoogleIdTokenVerifier::class);
    $badVerifier->shouldReceive('verify')
        ->once()
        ->with('invalid-google-token')
        ->andThrow(new AuthenticationException('Invalid or expired Google ID token.'));
    $this->app->instance(GoogleIdTokenVerifier::class, $badVerifier);

    $this->postJson('/api/v1/auth/google', [
        'id_token' => 'invalid-google-token',
    ])->assertStatus(401)
        ->assertJsonPath('code', 'UNAUTHENTICATED');
});

it('revokes only the current token on logout and all tokens on logout-all', function () {
    $user = User::factory()->create();
    $tokenA = $user->createToken('iphone')->plainTextToken;
    $tokenB = $user->createToken('android')->plainTextToken;

    // Logout device A -> revokes tokenA only
    $this->withToken($tokenA)
        ->postJson('/api/v1/auth/logout')
        ->assertOk();

    expect($user->tokens()->count())->toBe(1);

    // Clear Sanctum guard cache between token requests in the same test
    app('auth')->forgetGuards();

    $this->withToken($tokenA)
        ->getJson('/api/v1/me')
        ->assertStatus(401)
        ->assertJsonPath('code', 'UNAUTHENTICATED');

    app('auth')->forgetGuards();

    $this->withToken($tokenB)
        ->getJson('/api/v1/me')
        ->assertOk();

    // Add a third token then logout-all -> revokes every token
    $user->createToken('ipad');
    expect($user->tokens()->count())->toBe(2);

    app('auth')->forgetGuards();

    $this->withToken($tokenB)
        ->postJson('/api/v1/auth/logout-all')
        ->assertOk();

    expect($user->tokens()->count())->toBe(0);

    app('auth')->forgetGuards();

    $this->withToken($tokenB)
        ->getJson('/api/v1/me')
        ->assertStatus(401);
});

it('queues a password reset notification and resets the password', function () {
    Notification::fake();

    $user = User::factory()->create([
        'email' => 'resetme@example.com',
        'password' => Hash::make('oldpassword1'),
    ]);
    $user->createToken('old-session');

    $this->postJson('/api/v1/auth/forgot-password', [
        'email' => 'resetme@example.com',
    ])->assertOk();

    Notification::assertSentTo($user, QueuedResetPasswordNotification::class);

    $resetToken = Password::createToken($user);

    $this->postJson('/api/v1/auth/reset-password', [
        'token' => $resetToken,
        'email' => 'resetme@example.com',
        'password' => 'newpassword99',
        'password_confirmation' => 'newpassword99',
    ])->assertOk();

    expect(Hash::check('newpassword99', $user->fresh()->password))->toBeTrue()
        ->and($user->tokens()->count())->toBe(0);
});

it('rate limits auth endpoints to 5 attempts per minute per IP and email', function () {
    User::factory()->create([
        'email' => 'walker@example.com',
        'password' => Hash::make('correct-password'),
    ]);

    for ($i = 1; $i <= 5; $i++) {
        $this->postJson('/api/v1/auth/login', [
            'email' => 'walker@example.com',
            'password' => 'wrong-password',
        ])->assertStatus(401);
    }

    // 6th attempt within 1 minute for the same IP+email hits 429 RATE_LIMITED
    $this->postJson('/api/v1/auth/login', [
        'email' => 'walker@example.com',
        'password' => 'wrong-password',
    ])->assertStatus(429)
        ->assertJsonStructure(['message', 'code', 'errors'])
        ->assertJsonPath('code', 'RATE_LIMITED');

    // A different email from the same IP has its own bucket
    $this->postJson('/api/v1/auth/login', [
        'email' => 'other@example.com',
        'password' => 'wrong-password',
    ])->assertStatus(401);
});
