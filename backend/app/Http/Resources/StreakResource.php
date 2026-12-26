<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class StreakResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        /** @var array<string, mixed> $payload */
        $payload = $this->resource;

        return [
            'current' => $payload['current'],
            'longest' => $payload['longest'],
            'last_goal_date' => $payload['last_goal_date'],
            'last_processed_date' => $payload['last_processed_date'],
            'total_steps' => $payload['total_steps'],
            'freezes_available' => $payload['freezes_available'],
            'next_milestone' => $payload['next_milestone'],
            'month' => $payload['month'],
            'history' => $payload['history'],
            'freeze_history' => $payload['freeze_history'],
        ];
    }
}
