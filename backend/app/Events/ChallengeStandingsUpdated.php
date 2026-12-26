<?php

namespace App\Events;

use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcast;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

/**
 * Broadcasts live challenge standings over a private Reverb channel
 * (`private-challenges.{challengeId}`).
 */
class ChallengeStandingsUpdated implements ShouldBroadcast
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    /**
     * @param  list<array{user_id: int, total_steps: int, today_steps: int, rank: int}>  $standings
     */
    public function __construct(
        public readonly int $challengeId,
        public readonly ?int $leaderId,
        public readonly array $standings,
    ) {}

    /**
     * @return list<PrivateChannel>
     */
    public function broadcastOn(): array
    {
        return [
            new PrivateChannel("challenges.{$this->challengeId}"),
        ];
    }

    public function broadcastAs(): string
    {
        return 'challenge.standings.updated';
    }

    /**
     * @return array{challenge_id: int, leader_id: ?int, standings: list<array{user_id: int, total_steps: int, today_steps: int, rank: int}>}
     */
    public function broadcastWith(): array
    {
        return [
            'challenge_id' => $this->challengeId,
            'leader_id' => $this->leaderId,
            'standings' => $this->standings,
        ];
    }
}
