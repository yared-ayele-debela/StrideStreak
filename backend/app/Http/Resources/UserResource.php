<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\User
 */
class UserResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'username' => $this->username,
            'email' => $this->email,
            'avatar_path' => $this->avatar_path,
            'avatar_url' => $this->resolvedAvatarUrl(),
            'bio' => $this->bio,
            'daily_goal' => $this->daily_goal,
            'daily_step_goal' => $this->daily_step_goal,
            'timezone' => $this->timezone,
            'is_private' => (bool) $this->is_private,
            'followers_count' => (int) ($this->followers_count ?? 0),
            'following_count' => (int) ($this->following_count ?? 0),
            'onboarding_completed_at' => UserLocalDate::toIso8601Utc($this->onboarding_completed_at),
            'last_seen_at' => UserLocalDate::toIso8601Utc($this->last_seen_at),
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];
    }
}
