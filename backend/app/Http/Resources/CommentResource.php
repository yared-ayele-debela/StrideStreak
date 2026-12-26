<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\Comment
 */
class CommentResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $data = [
            'id' => $this->id,
            'post_id' => $this->post_id,
            'parent_id' => $this->parent_id,
            'body' => $this->body,
            'likes_count' => (int) $this->likes_count,
            'liked_by_me' => (bool) ($this->getAttribute('liked_by_me') ?? false),
            'author' => $this->relationLoaded('user') && $this->user !== null ? [
                'id' => $this->user->id,
                'name' => $this->user->name,
                'username' => $this->user->username,
                'avatar_url' => $this->user->resolvedAvatarUrl(),
                'streak' => [
                    'current' => (int) ($this->user->streak?->current ?? 0),
                    'longest' => (int) ($this->user->streak?->longest ?? 0),
                ],
            ] : null,
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];

        if ($this->parent_id === null) {
            $data['replies_count'] = (int) ($this->getAttribute('replies_count') ?? 0);
            $data['replies'] = $this->relationLoaded('replies')
                ? self::collection($this->replies)->resolve()
                : [];
        }

        return $data;
    }
}
