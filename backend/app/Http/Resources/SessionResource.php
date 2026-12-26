<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \Laravel\Sanctum\PersonalAccessToken
 */
class SessionResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $currentTokenId = $request->user()?->currentAccessToken()?->id;

        return [
            'id' => $this->id,
            'device_name' => $this->name,
            'last_used_at' => UserLocalDate::toIso8601Utc($this->last_used_at),
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
            'expires_at' => UserLocalDate::toIso8601Utc($this->expires_at),
            'is_current' => $currentTokenId !== null && $this->id === $currentTokenId,
        ];
    }
}
