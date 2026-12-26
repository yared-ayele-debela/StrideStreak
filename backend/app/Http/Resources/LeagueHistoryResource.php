<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\LeagueMember
 */
class LeagueHistoryResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $league = $this->league;
        $tier = $league?->leagueTier;

        return [
            'id' => $this->id,
            'league_id' => $this->league_id,
            'tier' => [
                'key' => $tier?->key ?? mb_strtolower((string) $league?->tier),
                'name' => $tier?->name ?? $league?->tier,
                'rank_order' => $tier?->rank_order,
            ],
            'week_start' => $league?->week_start?->toDateString(),
            'week_end' => $league?->week_end?->toDateString(),
            'weekly_steps' => (int) $this->weekly_steps,
            'final_rank' => $this->final_rank,
            'result' => $this->result,
            'result_seen_at' => UserLocalDate::toIso8601Utc($this->result_seen_at),
        ];
    }
}
