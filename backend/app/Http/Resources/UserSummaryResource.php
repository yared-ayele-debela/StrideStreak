<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Compact social profile representation returned in search, suggested users,
 * followers/following lists, and blocked lists.
 *
 * @mixin \App\Models\User
 */
class UserSummaryResource extends JsonResource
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
            'avatar_url' => $this->resolvedAvatarUrl(),
            'bio' => $this->bio,
            'is_private' => (bool) $this->is_private,
            'followers_count' => (int) ($this->followers_count ?? 0),
            'following_count' => (int) ($this->following_count ?? 0),
            'streak' => [
                'current' => (int) ($this->streak?->current ?? 0),
                'longest' => (int) ($this->streak?->longest ?? 0),
            ],
            'follow_status' => $this->getAttribute('viewer_follow_status') ?? 'none',
        ];
    }
}
