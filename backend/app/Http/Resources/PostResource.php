<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\Post
 */
class PostResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $author = $this->whenLoaded('user');

        return [
            'id' => $this->id,
            'type' => $this->type,
            'caption' => $this->caption,
            'image_path' => $this->image_path,
            'image_url' => $this->resolvedImageUrl(),
            'visibility' => $this->visibility,
            'streak_days' => $this->streak_days,
            'meta' => $this->meta,
            'likes_count' => (int) $this->likes_count,
            'comments_count' => (int) $this->comments_count,
            'liked_by_me' => (bool) ($this->getAttribute('liked_by_me') ?? false),
            'author' => $this->relationLoaded('user') && $this->user !== null ? [
                'id' => $this->user->id,
                'name' => $this->user->name,
                'username' => $this->user->username,
                'avatar_url' => $this->user->resolvedAvatarUrl(),
                'is_private' => (bool) $this->user->is_private,
                'streak' => [
                    'current' => (int) ($this->user->streak?->current ?? 0),
                    'longest' => (int) ($this->user->streak?->longest ?? 0),
                ],
            ] : $author,
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];
    }
}
