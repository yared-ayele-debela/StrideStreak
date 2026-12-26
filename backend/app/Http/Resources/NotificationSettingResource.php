<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\NotificationSetting
 */
class NotificationSettingResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'streak_reminders' => (bool) $this->streak_reminders,
            'cheers' => (bool) $this->cheers,
            'follows' => (bool) $this->follows,
            'challenges' => (bool) $this->challenges,
            'leagues' => (bool) $this->leagues,
            'likes_comments' => (bool) $this->likes_comments,
            'reminder_time' => $this->reminder_time,
        ];
    }
}
