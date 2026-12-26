<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\StepFlag
 */
class StepFlagResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'user_id' => $this->user_id,
            'user' => $this->whenLoaded('user', fn () => [
                'id' => $this->user->id,
                'name' => $this->user->name,
                'username' => $this->user->username,
                'leaderboard_excluded' => (bool) $this->user->leaderboard_excluded,
            ]),
            'date' => $this->date->toDateString(),
            'reason' => $this->reason,
            'severity' => $this->severity,
            'details' => $this->details ?? $this->metadata,
            'status' => $this->status,
            'reviewed_by' => $this->reviewed_by,
            'reviewed_at' => UserLocalDate::toIso8601Utc($this->reviewed_at),
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];
    }
}
