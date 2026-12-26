<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\DailyStep
 */
class DailyStepResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'date' => $this->date->toDateString(),
            'steps' => (int) $this->steps,
            'distance_m' => $this->distance_m,
            'calories' => $this->calories,
            'active_minutes' => $this->active_minutes,
            'source' => $this->source,
            'is_manual' => (bool) $this->is_manual,
            'is_validated' => (bool) ($this->is_validated ?? true),
            'validation_status' => $this->validation_status ?? 'clean',
            'synced_at' => UserLocalDate::toIso8601Utc($this->synced_at),
        ];
    }
}
