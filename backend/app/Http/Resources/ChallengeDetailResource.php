<?php

namespace App\Http\Resources;

use App\Models\Challenge;
use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Full challenge detail representation for GET /challenges/{id}, including
 * participants with total & today steps, day-by-day breakdown, leader_id, and
 * time_left_seconds.
 */
class ChallengeDetailResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        /** @var array{challenge: Challenge, leader_id: ?int, time_left_seconds: int, participants: list<array<string, mixed>>, days_breakdown: list<array<string, mixed>>} $payload */
        $payload = $this->resource;
        $challenge = $payload['challenge'];

        return [
            'id' => $challenge->id,
            'creator_id' => $challenge->creator_id,
            'name' => $challenge->name,
            'type' => $challenge->type,
            'duration_days' => (int) $challenge->duration_days,
            'start_date' => $challenge->start_date?->toDateString(),
            'end_date' => $challenge->end_date?->toDateString(),
            'status' => $challenge->status,
            'winner_id' => $challenge->winner_id,
            'is_tie' => (bool) $challenge->is_tie,
            'leader_id' => $payload['leader_id'],
            'time_left_seconds' => $payload['time_left_seconds'],
            'share_code' => $challenge->share_code,
            'share_url' => $challenge->shareUrl(),
            'deep_link' => $challenge->deepLink(),
            'creator' => $challenge->creator !== null ? [
                'id' => $challenge->creator->id,
                'name' => $challenge->creator->name,
                'username' => $challenge->creator->username,
                'avatar_url' => $challenge->creator->resolvedAvatarUrl(),
            ] : null,
            'participants' => $payload['participants'],
            'days_breakdown' => $payload['days_breakdown'],
            'created_at' => UserLocalDate::toIso8601Utc($challenge->created_at),
        ];
    }
}
