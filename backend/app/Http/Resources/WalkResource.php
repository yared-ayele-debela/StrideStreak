<?php

namespace App\Http\Resources;

use App\Services\WalkService;
use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\Walk
 */
class WalkResource extends JsonResource
{
    public function __construct(
        $resource,
        private readonly bool $includeFullRoute = false,
    ) {
        parent::__construct($resource);
    }

    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $viewer = $request->user();
        $isOwner = $viewer !== null && $viewer->id === $this->user_id;

        if ($isOwner) {
            $routePolyline = $this->route_polyline;
            $previewPolyline = $this->preview_polyline;
            $bbox = $this->bbox;
            $startLat = $this->start_lat;
            $startLng = $this->start_lng;
        } else {
            // Privacy zone: trim first & last 200 m and hide exact start coordinates.
            $safe = app(WalkService::class)->privacySafeRoute($this->resource);
            $routePolyline = $safe['route_polyline'];
            $previewPolyline = $safe['preview_polyline'];
            $bbox = $safe['bbox'];
            $startLat = null;
            $startLng = null;
        }

        $data = [
            'id' => $this->id,
            'user_id' => $this->user_id,
            'started_at' => UserLocalDate::toIso8601Utc($this->started_at),
            'ended_at' => UserLocalDate::toIso8601Utc($this->ended_at),
            'distance_m' => (int) $this->distance_m,
            'duration_s' => (int) $this->duration_s,
            'avg_pace_s_per_km' => $this->avg_pace_s_per_km,
            'steps' => $this->steps,
            'calories' => $this->calories,
            'preview_polyline' => $previewPolyline,
            'bbox' => $bbox,
            'is_valid' => (bool) $this->is_valid,
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];

        if ($this->includeFullRoute) {
            $data['route_polyline'] = $routePolyline;
            $data['start_lat'] = $startLat;
            $data['start_lng'] = $startLng;
            $data['privacy_trimmed'] = ! $isOwner;
        }

        return $data;
    }
}
