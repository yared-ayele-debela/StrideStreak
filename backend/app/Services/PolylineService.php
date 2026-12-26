<?php

namespace App\Services;

/**
 * Pure-PHP geospatial utilities for GPS walks:
 *  - Google Encoded Polyline (precision 5) encode & decode
 *  - Haversine great-circle distance in meters
 *  - Ramer-Douglas-Peucker (RDP) route simplification with meter tolerance
 *  - Privacy-zone trimming (first & last N meters removed)
 *  - Bounding box computation
 */
class PolylineService
{
    private const EARTH_RADIUS_M = 6371000.0;
    private const PRECISION_FACTOR = 1e5;

    /**
     * Encode a list of `{lat, lng}` points into a Google Encoded Polyline (precision 5).
     *
     * @param  list<array{lat: float, lng: float}>  $points
     */
    public function encode(array $points): string
    {
        $encoded = '';
        $prevLat = 0;
        $prevLng = 0;

        foreach ($points as $pt) {
            $lat = (int) round($pt['lat'] * self::PRECISION_FACTOR);
            $lng = (int) round($pt['lng'] * self::PRECISION_FACTOR);

            $encoded .= $this->encodeSignedValue($lat - $prevLat);
            $encoded .= $this->encodeSignedValue($lng - $prevLng);

            $prevLat = $lat;
            $prevLng = $lng;
        }

        return $encoded;
    }

    /**
     * Decode a precision-5 Google Encoded Polyline into `[{lat, lng}, ...]`.
     *
     * @return list<array{lat: float, lng: float}>
     */
    public function decode(string $polyline): array
    {
        $points = [];
        $index = 0;
        $length = strlen($polyline);
        $lat = 0;
        $lng = 0;

        while ($index < $length) {
            $lat += $this->decodeNextValue($polyline, $index, $length);
            if ($index >= $length) {
                break;
            }
            $lng += $this->decodeNextValue($polyline, $index, $length);

            $points[] = [
                'lat' => round($lat / self::PRECISION_FACTOR, 5),
                'lng' => round($lng / self::PRECISION_FACTOR, 5),
            ];
        }

        return $points;
    }

    /**
     * Great-circle Haversine distance in meters between two WGS84 points.
     */
    public function haversineMeters(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);

        $a = sin($dLat / 2) ** 2
            + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * (sin($dLng / 2) ** 2);

        $c = 2 * atan2(sqrt($a), sqrt(max(0.0, 1.0 - $a)));

        return self::EARTH_RADIUS_M * $c;
    }

    /**
     * Sum sequential Haversine distances across a polyline in meters.
     *
     * @param  list<array{lat: float, lng: float}>  $points
     */
    public function totalDistanceMeters(array $points): float
    {
        $count = count($points);
        if ($count < 2) {
            return 0.0;
        }

        $total = 0.0;
        for ($i = 1; $i < $count; $i++) {
            $total += $this->haversineMeters(
                $points[$i - 1]['lat'],
                $points[$i - 1]['lng'],
                $points[$i]['lat'],
                $points[$i]['lng'],
            );
        }

        return $total;
    }

    /**
     * Simplify a route with Ramer-Douglas-Peucker using a perpendicular tolerance in meters.
     *
     * @param  list<array{lat: float, lng: float}>  $points
     * @return list<array{lat: float, lng: float}>
     */
    public function simplifyRdp(array $points, float $toleranceMeters = 5.0): array
    {
        $count = count($points);
        if ($count <= 2 || $toleranceMeters <= 0.0) {
            return $points;
        }

        $first = $points[0];
        $last = $points[$count - 1];

        $maxDist = -1.0;
        $maxIndex = 0;

        for ($i = 1; $i < $count - 1; $i++) {
            $dist = $this->perpendicularDistanceMeters($points[$i], $first, $last);
            if ($dist > $maxDist) {
                $maxDist = $dist;
                $maxIndex = $i;
            }
        }

        if ($maxDist > $toleranceMeters) {
            $left = $this->simplifyRdp(array_slice($points, 0, $maxIndex + 1), $toleranceMeters);
            $right = $this->simplifyRdp(array_slice($points, $maxIndex), $toleranceMeters);

            return [...array_slice($left, 0, -1), ...$right];
        }

        return [$first, $last];
    }

    /**
     * Trim the first and last `$trimMeters` (default 200 m) off a route to protect
     * the walker's home/work start & end locations.
     *
     * @param  list<array{lat: float, lng: float}>  $points
     * @return list<array{lat: float, lng: float}>
     */
    public function trimPrivacyZone(array $points, float $trimMeters = 200.0): array
    {
        if (count($points) < 2) {
            return [];
        }

        $total = $this->totalDistanceMeters($points);
        if ($total <= ($trimMeters * 2)) {
            return [];
        }

        $trimmedStart = $this->trimLeading($points, $trimMeters);
        $reversed = array_reverse($trimmedStart);
        $trimmedBoth = $this->trimLeading($reversed, $trimMeters);

        return array_values(array_reverse($trimmedBoth));
    }

    /**
     * Compute bounding box `{min_lat, max_lat, min_lng, max_lng}` for a point list.
     *
     * @param  list<array{lat: float, lng: float}>  $points
     * @return array{min_lat: float, max_lat: float, min_lng: float, max_lng: float}|null
     */
    public function boundingBox(array $points): ?array
    {
        if ($points === []) {
            return null;
        }

        $minLat = $maxLat = $points[0]['lat'];
        $minLng = $maxLng = $points[0]['lng'];

        foreach ($points as $pt) {
            if ($pt['lat'] < $minLat) {
                $minLat = $pt['lat'];
            }
            if ($pt['lat'] > $maxLat) {
                $maxLat = $pt['lat'];
            }
            if ($pt['lng'] < $minLng) {
                $minLng = $pt['lng'];
            }
            if ($pt['lng'] > $maxLng) {
                $maxLng = $pt['lng'];
            }
        }

        return [
            'min_lat' => round($minLat, 6),
            'max_lat' => round($maxLat, 6),
            'min_lng' => round($minLng, 6),
            'max_lng' => round($maxLng, 6),
        ];
    }

    /**
     * @param  list<array{lat: float, lng: float}>  $points
     * @return list<array{lat: float, lng: float}>
     */
    private function trimLeading(array $points, float $trimMeters): array
    {
        $accumulated = 0.0;
        $count = count($points);

        for ($i = 1; $i < $count; $i++) {
            $a = $points[$i - 1];
            $b = $points[$i];
            $seg = $this->haversineMeters($a['lat'], $a['lng'], $b['lat'], $b['lng']);

            if ($accumulated + $seg >= $trimMeters) {
                $remaining = $trimMeters - $accumulated;
                $ratio = $seg > 0.0 ? ($remaining / $seg) : 0.0;
                $cutPoint = [
                    'lat' => round($a['lat'] + ($b['lat'] - $a['lat']) * $ratio, 5),
                    'lng' => round($a['lng'] + ($b['lng'] - $a['lng']) * $ratio, 5),
                ];

                return [$cutPoint, ...array_slice($points, $i)];
            }

            $accumulated += $seg;
        }

        return [];
    }

    /**
     * Perpendicular distance from point $p to line segment [$a, $b] in meters
     * via local equirectangular projection.
     *
     * @param  array{lat: float, lng: float}  $p
     * @param  array{lat: float, lng: float}  $a
     * @param  array{lat: float, lng: float}  $b
     */
    private function perpendicularDistanceMeters(array $p, array $a, array $b): float
    {
        $refLatRad = deg2rad(($a['lat'] + $b['lat']) / 2.0);
        $metersPerDegLat = 111320.0;
        $metersPerDegLng = 111320.0 * max(0.01, cos($refLatRad));

        $px = ($p['lng'] - $a['lng']) * $metersPerDegLng;
        $py = ($p['lat'] - $a['lat']) * $metersPerDegLat;
        $bx = ($b['lng'] - $a['lng']) * $metersPerDegLng;
        $by = ($b['lat'] - $a['lat']) * $metersPerDegLat;

        $segLenSq = ($bx * $bx) + ($by * $by);
        if ($segLenSq <= 1e-9) {
            return hypot($px, $py);
        }

        $t = max(0.0, min(1.0, (($px * $bx) + ($py * $by)) / $segLenSq));
        $projX = $t * $bx;
        $projY = $t * $by;

        return hypot($px - $projX, $py - $projY);
    }

    private function encodeSignedValue(int $value): string
    {
        $shifted = $value << 1;
        if ($value < 0) {
            $shifted = ~$shifted;
        }

        $out = '';
        while ($shifted >= 0x20) {
            $out .= chr((0x20 | ($shifted & 0x1F)) + 63);
            $shifted >>= 5;
        }
        $out .= chr($shifted + 63);

        return $out;
    }

    private function decodeNextValue(string $polyline, int &$index, int $length): int
    {
        $result = 0;
        $shift = 0;

        do {
            $byte = ord($polyline[$index++]) - 63;
            $result |= ($byte & 0x1F) << $shift;
            $shift += 5;
        } while ($byte >= 0x20 && $index < $length);

        return ($result & 1) !== 0 ? ~($result >> 1) : ($result >> 1);
    }
}
