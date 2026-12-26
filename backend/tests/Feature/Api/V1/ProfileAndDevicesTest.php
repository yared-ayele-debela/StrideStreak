<?php

use App\Http\Resources\UserResource;
use App\Models\DeviceToken;
use App\Models\User;
use App\Support\ApiResponse;
use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;

it('checks username availability, format rules, reserved words, and duplicates', function () {
    User::factory()->create(['username' => 'maya_walks']);

    // Valid & available
    $this->getJson('/api/v1/usernames/check?username=Stride_Hero99')
        ->assertOk()
        ->assertJsonPath('data.username', 'stride_hero99')
        ->assertJsonPath('data.available', true)
        ->assertJsonPath('data.reason', null);

    // Duplicate (case-insensitive)
    $this->getJson('/api/v1/usernames/check?username=MAYA_WALKS')
        ->assertOk()
        ->assertJsonPath('data.available', false);

    // Reserved word blocked
    $this->getJson('/api/v1/usernames/check?username=admin')
        ->assertOk()
        ->assertJsonPath('data.available', false)
        ->assertJsonPath('data.reason', 'This username is reserved.');

    // Invalid format (too short & disallowed characters)
    $this->getJson('/api/v1/usernames/check?username=ab')
        ->assertOk()
        ->assertJsonPath('data.available', false);

    $this->getJson('/api/v1/usernames/check?username=bad-handle!')
        ->assertOk()
        ->assertJsonPath('data.available', false);
});

it('rejects duplicate usernames and returns consistent 422 validation error format', function () {
    User::factory()->create(['username' => 'taken_name']);
    $user = User::factory()->needsOnboarding()->create();
    Sanctum::actingAs($user);

    // Duplicate username on onboarding completion
    $this->postJson('/api/v1/me/onboarding/complete', [
        'username' => 'TAKEN_NAME',
        'daily_goal' => 10000,
    ])->assertStatus(422)
        ->assertJsonStructure(['message', 'code', 'errors' => ['username']])
        ->assertJsonPath('code', 'VALIDATION_ERROR');

    // Invalid bio (>160 chars), daily_goal (>50000), and timezone on PATCH /me
    $this->patchJson('/api/v1/me', [
        'bio' => str_repeat('a', 161),
        'daily_goal' => 75000,
        'timezone' => 'Mars/Olympus_Mons',
    ])->assertStatus(422)
        ->assertJsonPath('code', 'VALIDATION_ERROR')
        ->assertJsonStructure([
            'message',
            'code',
            'errors' => ['bio', 'daily_goal', 'timezone'],
        ]);
});

it('updates /me profile and completes onboarding', function () {
    $user = User::factory()->needsOnboarding()->create();
    Sanctum::actingAs($user);

    $this->postJson('/api/v1/me/onboarding/complete', [
        'username' => 'Fresh_Walker',
        'daily_goal' => 10500,
        'timezone' => 'Europe/London',
    ])->assertOk()
        ->assertJsonPath('data.username', 'fresh_walker')
        ->assertJsonPath('data.daily_goal', 10500)
        ->assertJsonPath('data.timezone', 'Europe/London');

    expect($user->fresh()->onboarding_completed_at)->not->toBeNull();

    $this->patchJson('/api/v1/me', [
        'name' => 'Updated Strider',
        'bio' => 'Walking 10k steps every single day!',
        'daily_goal' => 12000,
        'timezone' => 'America/New_York',
        'is_private' => true,
    ])->assertOk()
        ->assertJsonPath('data.name', 'Updated Strider')
        ->assertJsonPath('data.bio', 'Walking 10k steps every single day!')
        ->assertJsonPath('data.daily_goal', 12000)
        ->assertJsonPath('data.timezone', 'America/New_York')
        ->assertJsonPath('data.is_private', true);
});

it('uploads avatar resized to 512x512 on s3, deletes old avatar, and rejects invalid files', function () {
    Storage::fake('s3');

    $user = User::factory()->create();
    Sanctum::actingAs($user);

    // Reject unsupported file type
    $this->postJson('/api/v1/me/avatar', [
        'avatar' => UploadedFile::fake()->create('doc.pdf', 100, 'application/pdf'),
    ])->assertStatus(422)
        ->assertJsonPath('code', 'VALIDATION_ERROR')
        ->assertJsonStructure(['errors' => ['avatar']]);

    // Upload first wide image -> resized/cropped to 512x512 under avatars/{user_id}/
    $firstUpload = UploadedFile::fake()->image('walk_photo.jpg', 1200, 800);
    $firstResponse = $this->postJson('/api/v1/me/avatar', [
        'avatar' => $firstUpload,
    ])->assertOk();

    $firstPath = $firstResponse->json('data.avatar_path');
    expect($firstPath)->toStartWith("avatars/{$user->id}/");
    Storage::disk('s3')->assertExists($firstPath);

    $binary = Storage::disk('s3')->get($firstPath);
    $dimensions = getimagesizefromstring($binary);
    expect($dimensions[0])->toBe(512)
        ->and($dimensions[1])->toBe(512);

    // Upload second avatar -> old S3 object is deleted
    $secondUpload = UploadedFile::fake()->image('new_avatar.png', 900, 900);
    $secondResponse = $this->postJson('/api/v1/me/avatar', [
        'avatar' => $secondUpload,
    ])->assertOk();

    $secondPath = $secondResponse->json('data.avatar_path');
    expect($secondPath)->not->toBe($firstPath);
    Storage::disk('s3')->assertMissing($firstPath);
    Storage::disk('s3')->assertExists($secondPath);
});

it('registers and deletes FCM device tokens with ownership policy enforcement', function () {
    $owner = User::factory()->create();
    $stranger = User::factory()->create();

    Sanctum::actingAs($owner);

    $this->postJson('/api/v1/devices', [
        'token' => 'fcm-device-token-abc123',
        'platform' => 'ios',
    ])->assertCreated()
        ->assertJsonPath('data.token', 'fcm-device-token-abc123')
        ->assertJsonPath('data.platform', 'ios');

    expect(DeviceToken::where('token', 'fcm-device-token-abc123')->count())->toBe(1);

    // Another user cannot delete owner's token -> 403 FORBIDDEN
    Sanctum::actingAs($stranger);
    $this->deleteJson('/api/v1/devices/fcm-device-token-abc123')
        ->assertStatus(403)
        ->assertJsonPath('code', 'FORBIDDEN');

    // Owner deletes their token -> 204 No Content
    Sanctum::actingAs($owner);
    $this->deleteJson('/api/v1/devices/fcm-device-token-abc123')
        ->assertNoContent();

    expect(DeviceToken::where('token', 'fcm-device-token-abc123')->exists())->toBeFalse();

    // Missing token -> 404 NOT_FOUND
    $this->deleteJson('/api/v1/devices/does-not-exist')
        ->assertStatus(404)
        ->assertJsonPath('code', 'NOT_FOUND');
});

it('returns JSON for unknown API routes, cursor pagination envelope, and local user date helper', function () {
    $this->getJson('/api/v1/does-not-exist')
        ->assertStatus(404)
        ->assertJsonStructure(['message', 'code', 'errors'])
        ->assertJsonPath('code', 'NOT_FOUND');

    // Verify reusable cursor pagination envelope
    User::factory()->count(4)->create();
    $paginator = User::query()->orderBy('id')->cursorPaginate(2);
    $payload = ApiResponse::cursorPaginated($paginator, UserResource::class)->getData(true);

    expect($payload)->toHaveKeys(['data', 'meta'])
        ->and($payload['data'])->toHaveCount(2)
        ->and($payload['meta']['has_more'])->toBeTrue()
        ->and($payload['meta']['next_cursor'])->not->toBeNull();

    // Verify user local date calculation using IANA timezone
    $tokyoUser = User::factory()->create(['timezone' => 'Asia/Tokyo']);
    $utcInstant = CarbonImmutable::parse('2026-12-20T16:30:00Z');
    expect(UserLocalDate::forUser($tokyoUser, $utcInstant))->toBe('2026-12-21');
});
