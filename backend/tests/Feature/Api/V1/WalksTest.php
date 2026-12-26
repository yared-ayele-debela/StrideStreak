<?php

use App\Models\Follow;
use App\Models\Post;
use App\Models\User;
use App\Models\Walk;
use App\Services\PolylineService;
use Laravel\Sanctum\Sanctum;

/**
 * Generate a realistic ~1 km straight-with-bend GPS walk (roughly 100 m per 0.0009 deg lat).
 *
 * @return list<array{lat: float, lng: float, t: float, acc: float}>
 */
function generateWalkPoints(int $count = 20, float $stepDeg = 0.00045, float $secondsPerStep = 40.0): array
{
    $points = [];
    for ($i = 0; $i < $count; $i++) {
        // Add a realistic corner bend halfway through so RDP preserves route shape
        $lat = 48.8566 + ($i <= 10 ? $i * $stepDeg : 10 * $stepDeg);
        $lng = 2.3522 + ($i <= 10 ? 0.0 : ($i - 10) * $stepDeg * 1.4);
        $points[] = [
            'lat' => round($lat, 6),
            'lng' => round($lng, 6),
            't' => $i * $secondsPerStep,
            'acc' => 8.0,
        ];
    }

    return $points;
}

it('recomputes haversine distance, rejects >10% mismatch, simplifies with RDP, posts walk, and computes stats', function () {
    $poly = app(PolylineService::class);
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    $points = generateWalkPoints(20, 0.00045, 40.0); // ~1000m in 760s (~4.7 km/h)
    // Inject an inaccurate GPS point (>30m acc) that should be dropped
    array_splice($points, 5, 0, [['lat' => 49.5, 'lng' => 3.5, 't' => 200.0, 'acc' => 45.0]]);
    $cleanCoords = array_values(array_map(
        fn ($p) => ['lat' => $p['lat'], 'lng' => $p['lng']],
        array_filter($points, fn ($p) => $p['acc'] <= 30.0),
    ));
    $exactDist = (int) round($poly->totalDistanceMeters($cleanCoords));

    // >10% client distance mismatch is rejected (422)
    $this->postJson('/api/v1/walks', [
        'started_at' => now()->subMinutes(15)->toIso8601String(),
        'ended_at' => now()->toIso8601String(),
        'distance_m' => (int) round($exactDist * 1.35),
        'duration_s' => 760,
        'route' => $points,
    ])->assertStatus(422)
        ->assertJsonStructure(['errors' => ['distance_m']]);

    // Valid walk within 10% -> stored with RDP-simplified polyline preserving shape
    $resp = $this->postJson('/api/v1/walks', [
        'started_at' => now()->subMinutes(15)->toIso8601String(),
        'ended_at' => now()->toIso8601String(),
        'distance_m' => $exactDist,
        'duration_s' => 760,
        'steps' => 1400,
        'calories' => 75,
        'route' => $points,
    ])->assertCreated()
        ->assertJsonPath('data.is_valid', true)
        ->assertJsonPath('data.privacy_trimmed', false);

    $walkId = $resp->json('data.id');
    $storedPoints = $poly->decode($resp->json('data.route_polyline'));
    // L-shaped route of 20 collinear-segment points simplifies cleanly to 3 corner points!
    expect(count($storedPoints))->toBeLessThan(count($cleanCoords))
        ->and(count($storedPoints))->toBeGreaterThanOrEqual(3);

    // Distance of simplified L-shape stays within 1% of original
    $simplifiedDist = $poly->totalDistanceMeters($storedPoints);
    expect(abs($simplifiedDist - $exactDist) / $exactDist)->toBeLessThan(0.01);

    // Create a walk post from the valid walk
    $this->postJson("/api/v1/walks/{$walkId}/post", [
        'caption' => 'Evening Seine stroll',
        'visibility' => 'public',
    ])->assertCreated()
        ->assertJsonPath('data.type', Post::TYPE_WALK)
        ->assertJsonPath('data.meta.walk_id', $walkId);

    // Stats include the valid walk
    $this->getJson('/api/v1/walks/stats')
        ->assertOk()
        ->assertJsonPath('data.total_walks', 1)
        ->assertJsonPath('data.total_distance_m', $exactDist)
        ->assertJsonPath('data.weekly_distance_m', $exactDist);

    // Cursor-paginated list returns thumbnail data
    $this->getJson('/api/v1/walks')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonStructure(['data' => [['id', 'preview_polyline', 'distance_m', 'is_valid']]]);
});

it('marks excessive speed or teleport walks invalid and excludes them from stats and posts', function () {
    $poly = app(PolylineService::class);
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    // ~1000m completed in 120s => ~30 km/h (> 12 km/h) -> stored with is_valid=false
    $points = generateWalkPoints(20, 0.00045, 6.0);
    $dist = (int) round($poly->totalDistanceMeters($points));

    $fastResp = $this->postJson('/api/v1/walks', [
        'started_at' => now()->subMinutes(5)->toIso8601String(),
        'ended_at' => now()->toIso8601String(),
        'distance_m' => $dist,
        'duration_s' => 120,
        'route' => $points,
    ])->assertCreated()
        ->assertJsonPath('data.is_valid', false);

    $fastWalkId = $fastResp->json('data.id');

    // Invalid walk cannot generate a post -> 422
    $this->postJson("/api/v1/walks/{$fastWalkId}/post", ['caption' => 'Too fast'])
        ->assertStatus(422);

    // Invalid walk excluded from stats
    $this->getJson('/api/v1/walks/stats')
        ->assertOk()
        ->assertJsonPath('data.total_walks', 0)
        ->assertJsonPath('data.total_distance_m', 0);
});

it('trims first and last 200m privacy zone for other viewers and enforces permissions', function () {
    $poly = app(PolylineService::class);
    $owner = User::factory()->create(['is_private' => true]);
    $follower = User::factory()->create();
    $stranger = User::factory()->create();

    Follow::create(['follower_id' => $follower->id, 'following_id' => $owner->id, 'status' => Follow::STATUS_ACCEPTED]);

    $points = generateWalkPoints(20, 0.0005, 45.0); // ~1200m
    $dist = (int) round($poly->totalDistanceMeters($points));

    Sanctum::actingAs($owner);
    $created = $this->postJson('/api/v1/walks', [
        'started_at' => now()->subMinutes(20)->toIso8601String(),
        'ended_at' => now()->toIso8601String(),
        'distance_m' => $dist,
        'duration_s' => 900,
        'route' => $points,
    ])->assertCreated();

    $walkId = $created->json('data.id');
    $ownerStartLat = $created->json('data.start_lat');
    $ownerDecoded = $poly->decode($created->json('data.route_polyline'));
    expect($ownerStartLat)->not->toBeNull();

    // Non-follower of private user gets 403
    Sanctum::actingAs($stranger);
    $this->getJson("/api/v1/walks/{$walkId}")->assertStatus(403);
    $this->deleteJson("/api/v1/walks/{$walkId}")->assertStatus(403);

    // Accepted follower can view, with start_lat/lng hidden and 200m trimmed from both ends (~400m shorter)
    Sanctum::actingAs($follower);
    $followerView = $this->getJson("/api/v1/walks/{$walkId}")
        ->assertOk()
        ->assertJsonPath('data.privacy_trimmed', true)
        ->assertJsonPath('data.start_lat', null)
        ->assertJsonPath('data.start_lng', null);

    $trimmedDecoded = $poly->decode($followerView->json('data.route_polyline'));
    $fullLen = $poly->totalDistanceMeters($ownerDecoded);
    $trimmedLen = $poly->totalDistanceMeters($trimmedDecoded);

    expect($trimmedLen)->toBeLessThan($fullLen - 350.0)
        ->and($trimmedLen)->toBeGreaterThan($fullLen - 450.0);

    // Owner deletes walk -> 204
    Sanctum::actingAs($owner);
    $this->deleteJson("/api/v1/walks/{$walkId}")->assertNoContent();
    expect(Walk::find($walkId))->toBeNull();
});
