<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\RecentSearch
 */
class RecentSearchResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'query' => $this->query,
            'user' => $this->searched_user_id !== null
                ? new UserSummaryResource($this->whenLoaded('searchedUser'))
                : null,
            'updated_at' => UserLocalDate::toIso8601Utc($this->updated_at),
        ];
    }
}
