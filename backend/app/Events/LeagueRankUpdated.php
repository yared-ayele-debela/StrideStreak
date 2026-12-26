<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Broadcasts throttled live rank changes over a private Reverb channel
 * (`private-leagues.{leagueId}`).
 */
class LeagueRankUpdated implements ShouldBroadcast
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    public function __construct(
        public readonly int $leagueId,
        public readonly int $rank,
        public readonly int $weeklySteps,
        public readonly int $userId,
    ) {}

    /**
     * @return list<PrivateChannel>
     */
    public function broadcastOn(): array
    {
        return [
            new PrivateChannel("leagues.{$this->leagueId}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'league.rank.updated';
    }

    /**
     * @return array{league_id: int, rank: int, weekly_steps: int, user_id: int}
     */
    public function broadcastWith(): array
    {
        return [
            'league_id' => $this->leagueId,
            'rank' => $this->rank,
            'weekly_steps' => $this->weeklySteps,
            'user_id' => $this->userId,
        ];
    }
}
