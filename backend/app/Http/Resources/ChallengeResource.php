<?php

namespace App\Http\Resources;

use App\Models\ChallengeParticipant;
use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Compact challenge representation for lists and mutation responses.
 *
 * @mixin \App\Models\Challenge
 */
class ChallengeResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $viewerId = $request->user()?->id;
        $myParticipant = $this->relationLoaded('participants') && $viewerId !== null
            ? $this->participants->firstWhere('user_id', $viewerId)
            : null;

        $participantsCount = $this->relationLoaded('participants')
            ? $this->participants->whereIn('status', [
                ChallengeParticipant::STATUS_ACCEPTED,
                ChallengeParticipant::STATUS_INVITED,
            ])->count()
            : ($this->participants_count ?? 0);

        return [
            'id' => $this->id,
            'creator_id' => $this->creator_id,
            'name' => $this->name,
            'type' => $this->type,
            'duration_days' => (int) $this->duration_days,
            'start_date' => $this->start_date?->toDateString(),
            'end_date' => $this->end_date?->toDateString(),
            'status' => $this->status,
            'winner_id' => $this->winner_id,
            'is_tie' => (bool) $this->is_tie,
            'share_code' => $this->share_code,
            'share_url' => $this->shareUrl(),
            'deep_link' => $this->deepLink(),
            'time_left_seconds' => $this->timeLeftSeconds(),
            'participants_count' => (int) $participantsCount,
            'my_status' => $myParticipant?->status,
            'creator' => $this->relationLoaded('creator') && $this->creator !== null ? [
                'id' => $this->creator->id,
                'name' => $this->creator->name,
                'username' => $this->creator->username,
                'avatar_url' => $this->creator->resolvedAvatarUrl(),
            ] : null,
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];
    }
}
