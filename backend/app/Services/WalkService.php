<?php

namespace App\Services;

use App\Models\Post;
use App\Models\User;
use App\Models\Walk;
use Carbon\CarbonImmutable;
use Illuminate\Validation\ValidationException;

/**
 * Validates, simplifies, stores, and summarizes GPS walks with privacy-zone
 * trimming (first & last 200 m stripped for non-owners).
 */
class WalkService
{
    public const MAX_ACCURACY_M = 30.0;
    public const MAX_SPEED_KMH = 12.0;
    public const MAX_DURATION_S = 21600; // 6 hours
    public const TELEPORT_MAX_M_PER_SEC = 100.0;
    public const MIN_VALID_POINTS = 3;
    public const DISTANCE_TOLERANCE_RATIO = 0.10; // 10%
    public const RDP_TOLERANCE_M = 5.0;
    public const PREVIEW_RDP_TOLERANCE_M = 35.0;
    public const PRIVACY_TRIM_M = 200.0;

    public function __construct(
        private readonly PolylineService $polylineService,
        private readonly PostService $postService,
    ) {}

    /**
     * Validate and store a GPS walk.
     *  - Rejects (422) if recomputed Haversine distance differs >10% from client distance_m
     *  - Stores with is_valid=false if speed >12 km/h, duration >6h, teleport jump, or <3 valid points
     *
     * @param  array<string, mixed>  $data
     */
    public function createWalk(User $user, array $data): Walk
    {
        $startedAt = CarbonImmutable::parse((string) $data['started_at'])->utc();
        $endedAt = CarbonImmutable::parse((string) $data['ended_at'])->utc();
        $durationS = (int) $data['duration_s'];
        $clientDistanceM = (int) $data['distance_m'];

        $rawPoints = $this->extractPoints($data);

        // Filter out inaccurate GPS readings (> 30 m accuracy).
        $validPoints = array_values(array_filter(
            $rawPoints,
            fn (array $pt): bool => ! isset($pt['acc']) || $pt['acc'] === null || ((float) $pt['acc']) <= self::MAX_ACCURACY_M,
        ));

        $coords = array_map(
            fn (array $pt): array => ['lat' => (float) $pt['lat'], 'lng' => (float) $pt['lng']],
            $validPoints,
        );

        $recomputedDistanceM = $this->polylineService->totalDistanceMeters($coords);

        // Reject if recomputed distance differs from client-reported distance by >10%
        // (when at least 2 points exist to compute a distance).
        if (count($coords) >= 2) {
            $baseline = max(1.0, $recomputedDistanceM);
            $diffRatio = abs($clientDistanceM - $recomputedDistanceM) / $baseline;

            if ($diffRatio > self::DISTANCE_TOLERANCE_RATIO) {
                throw ValidationException::withMessages([
                    'distance_m' => [sprintf(
                        'Reported distance (%dm) differs from GPS route distance (%dm) by more than 10%%.',
                        $clientDistanceM,
                        (int) round($recomputedDistanceM),
                    )],
                ]);
            }
        }

        // Determine validity flags (invalid walks are stored with is_valid=false).
        $invalidReason = $this->detectInvalidReason($validPoints, $recomputedDistanceM, $durationS);
        $isValid = $invalidReason === null;

        // Simplify route with RDP (~5m tolerance) and build tiny preview polyline.
        $simplified = $this->polylineService->simplifyRdp($coords, self::RDP_TOLERANCE_M);
        $preview = $this->polylineService->simplifyRdp($simplified, self::PREVIEW_RDP_TOLERANCE_M);

        $routePolyline = $this->polylineService->encode($simplified);
        $previewPolyline = $this->polylineService->encode($preview);
        $bbox = $this->polylineService->boundingBox($simplified);

        $distanceM = (int) round($recomputedDistanceM);
        $avgPace = ($distanceM > 0 && $durationS > 0)
            ? (int) round($durationS / ($distanceM / 1000.0))
            : null;

        return Walk::create([
            'user_id' => $user->id,
            'started_at' => $startedAt,
            'ended_at' => $endedAt,
            'distance_m' => $distanceM,
            'duration_s' => $durationS,
            'avg_pace_s_per_km' => $avgPace,
            'steps' => isset($data['steps']) ? (int) $data['steps'] : null,
            'calories' => isset($data['calories']) ? (int) $data['calories'] : null,
            'route_polyline' => $routePolyline,
            'preview_polyline' => $previewPolyline,
            'start_lat' => $simplified[0]['lat'] ?? null,
            'start_lng' => $simplified[0]['lng'] ?? null,
            'bbox' => $bbox,
            'is_valid' => $isValid,
            'invalid_reason' => $invalidReason,
        ]);
    }

    /**
     * Create a `type = walk` feed post from a valid walk (always trims 200 m privacy zone
     * from the shared polyline thumbnail so exact start/end are never leaked).
     *
     * @param  array{caption?: ?string, visibility?: string}  $data
     */
    public function createPostFromWalk(User $owner, Walk $walk, array $data): Post
    {
        if (! $walk->is_valid) {
            throw ValidationException::withMessages([
                'walk' => ['Invalid walks cannot be shared as posts.'],
            ]);
        }

        $trimmedPoints = $this->trimmedPointsForWalk($walk);
        $thumbnailPolyline = $this->polylineService->encode(
            $this->polylineService->simplifyRdp($trimmedPoints, self::PREVIEW_RDP_TOLERANCE_M),
        );

        return $this->postService->createPost($owner, [
            'type' => Post::TYPE_WALK,
            'caption' => $data['caption'] ?? null,
            'visibility' => $data['visibility'] ?? Post::VISIBILITY_PUBLIC,
            'meta' => [
                'walk_id' => $walk->id,
                'distance_m' => $walk->distance_m,
                'duration_s' => $walk->duration_s,
                'avg_pace_s_per_km' => $walk->avg_pace_s_per_km,
                'steps' => $walk->steps,
                'polyline_thumbnail' => $thumbnailPolyline,
            ],
        ]);
    }

    /**
     * Return privacy-trimmed route polyline & bbox for non-owner viewers (first & last 200 m stripped).
     *
     * @return array{route_polyline: string, preview_polyline: string, bbox: ?array<string, float>}
     */
    public function privacySafeRoute(Walk $walk): array
    {
        $trimmed = $this->trimmedPointsForWalk($walk);
        $preview = $this->polylineService->simplifyRdp($trimmed, self::PREVIEW_RDP_TOLERANCE_M);

        return [
            'route_polyline' => $this->polylineService->encode($trimmed),
            'preview_polyline' => $this->polylineService->encode($preview),
            'bbox' => $this->polylineService->boundingBox($trimmed),
        ];
    }

    /**
     * Aggregate totals + current week distance from valid walks only.
     *
     * @return array<string, mixed>
     */
    public function statsForUser(User $user): array
    {
        $weekStart = CarbonImmutable::now('UTC')->startOfWeek(CarbonImmutable::MONDAY);

        $validQuery = Walk::query()
            ->where('user_id', $user->id)
            ->where('is_valid', true);

        $totals = (clone $validQuery)
            ->selectRaw('COUNT(*) as total_walks, COALESCE(SUM(distance_m), 0) as total_distance_m, COALESCE(SUM(duration_s), 0) as total_duration_s, COALESCE(SUM(steps), 0) as total_steps')
            ->first();

        $weekly = (clone $validQuery)
            ->where('started_at', '>=', $weekStart->toDateTimeString())
            ->selectRaw('COUNT(*) as weekly_walks, COALESCE(SUM(distance_m), 0) as weekly_distance_m, COALESCE(SUM(duration_s), 0) as weekly_duration_s')
            ->first();

        $totalDistance = (int) ($totals?->total_distance_m ?? 0);
        $totalDuration = (int) ($totals?->total_duration_s ?? 0);

        return [
            'total_walks' => (int) ($totals?->total_walks ?? 0),
            'total_distance_m' => $totalDistance,
            'total_duration_s' => $totalDuration,
            'total_steps' => (int) ($totals?->total_steps ?? 0),
            'avg_pace_s_per_km' => $totalDistance > 0
                ? (int) round($totalDuration / ($totalDistance / 1000.0))
                : null,
            'weekly_walks' => (int) ($weekly?->weekly_walks ?? 0),
            'weekly_distance_m' => (int) ($weekly?->weekly_distance_m ?? 0),
            'weekly_duration_s' => (int) ($weekly?->weekly_duration_s ?? 0),
        ];
    }

    /**
     * @return list<array{lat: float, lng: float}>
     */
    private function trimmedPointsForWalk(Walk $walk): array
    {
        $decoded = $this->polylineService->decode($walk->route_polyline);

        return $this->polylineService->trimPrivacyZone($decoded, self::PRIVACY_TRIM_M);
    }

    /**
     * @param  array<string, mixed>  $data
     * @return list<array{lat: float, lng: float, t?: ?float, acc?: ?float}>
     */
    private function extractPoints(array $data): array
    {
        if (! empty($data['route']) && is_array($data['route'])) {
            return array_values(array_map(fn (array $pt): array => [
                'lat' => (float) $pt['lat'],
                'lng' => (float) $pt['lng'],
                't' => isset($pt['t']) ? (float) $pt['t'] : null,
                'acc' => isset($pt['acc']) ? (float) $pt['acc'] : null,
            ], $data['route']));
        }

        if (! empty($data['polyline']) && is_string($data['polyline'])) {
            return $this->polylineService->decode($data['polyline']);
        }

        return [];
    }

    /**
     * @param  list<array{lat: float, lng: float, t?: ?float, acc?: ?float}>  $validPoints
     */
    private function detectInvalidReason(array $validPoints, float $distanceM, int $durationS): ?string
    {
        if (count($validPoints) < self::MIN_VALID_POINTS) {
            return 'insufficient_points';
        }

        if ($durationS <= 0 || $durationS > self::MAX_DURATION_S) {
            return 'duration_exceeded';
        }

        $avgSpeedKmh = ($distanceM / $durationS) * 3.6;
        if ($avgSpeedKmh > self::MAX_SPEED_KMH) {
            return 'speed_exceeded';
        }

        // Detect teleport jumps (>100 m between consecutive points <=1 s apart).
        $count = count($validPoints);
        for ($i = 1; $i < $count; $i++) {
            $prev = $validPoints[$i - 1];
            $curr = $validPoints[$i];

            if (isset($prev['t'], $curr['t']) && $prev['t'] !== null && $curr['t'] !== null) {
                $dt = abs($curr['t'] - $prev['t']);
                if ($dt <= 1.0) {
                    $segM = $this->polylineService->haversineMeters(
                        $prev['lat'],
                        $prev['lng'],
                        $curr['lat'],
                        $curr['lng'],
                    );
                    if ($segM > self::TELEPORT_MAX_M_PER_SEC) {
                        return 'teleport_jump';
                    }
                }
            }
        }

        return null;
    }
}
