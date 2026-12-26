<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class HomeSummaryResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        /** @var array<string, mixed> $payload */
        $payload = $this->resource;

        return [
            'user' => $payload['user'],
            'today' => $payload['today'],
            'streak' => $payload['streak'],
            'week_strip' => $payload['week_strip'],
            'freezes_available' => $payload['freezes_available'],
            'streak_at_risk' => $payload['streak_at_risk'],
            'active_challenge' => $payload['active_challenge'],
            'friends_walking_now' => $payload['friends_walking_now'],
        ];
    }
}
