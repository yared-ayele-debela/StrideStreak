<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\Follow
 */
class FollowRequestResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'status' => $this->status,
            'follower' => new UserSummaryResource($this->whenLoaded('follower')),
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];
    }
}
