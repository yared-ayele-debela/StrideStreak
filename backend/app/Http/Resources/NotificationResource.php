<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\AppNotification
 */
class NotificationResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $created = $this->created_at ? CarbonImmutable::instance($this->created_at)->utc() : CarbonImmutable::now('UTC');
        $tz = $request->user()?->timezone ?: 'UTC';
        $localNow = CarbonImmutable::now('UTC')->setTimezone($tz);
        $localCreated = $created->setTimezone($tz);

        if ($localCreated->isSameDay($localNow)) {
            $section = 'today';
        } elseif ($localCreated->gte($localNow->subDays(7)->startOfDay())) {
            $section = 'this_week';
        } else {
            $section = 'earlier';
        }

        return [
            'id' => $this->id,
            'type' => $this->type,
            'title' => $this->title,
            'body' => $this->body,
            'data' => $this->data ?? [],
            'group_key' => $this->group_key,
            'section' => $section,
            'read' => $this->read_at !== null,
            'read_at' => UserLocalDate::toIso8601Utc($this->read_at),
            'actor' => $this->relationLoaded('actor') && $this->actor !== null ? [
                'id' => $this->actor->id,
                'name' => $this->actor->name,
                'username' => $this->actor->username,
                'avatar_url' => $this->actor->resolvedAvatarUrl(),
            ] : null,
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];
    }
}
