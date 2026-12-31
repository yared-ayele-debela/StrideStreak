<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class TodayStepsResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        /** @var array<string, mixed> $summary */
        $summary = $this->resource;

        return [
            'date' => $summary['date'],
            'steps' => $summary['steps'],
            'goal' => $summary['goal'],
            'remaining' => $summary['remaining'],
            'percent' => $summary['percent'],
            'distance' => $summary['distance_m'] ?? 0,
            'distance_m' => $summary['distance_m'],
            'calories' => $summary['calories'] ?? 0,
            'active_minutes' => $summary['active_minutes'] ?? 0,
            'source' => $summary['source'],
            'is_manual' => $summary['is_manual'],
            'validation_status' => $summary['validation_status'] ?? 'clean',
            'synced_at' => UserLocalDate::toIso8601Utc($summary['synced_at']),
        ];
    }
}
