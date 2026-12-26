<?php

namespace App\Events;

use App\Models\League;
use App\Models\LeagueTier;
use App\Models\User;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

class LeaguePromoted
{
    use Dispatchable, SerializesModels;

    public function __construct(
        public readonly User $user,
        public readonly League $league,
        public readonly LeagueTier $fromTier,
        public readonly LeagueTier $toTier,
    ) {}
}
