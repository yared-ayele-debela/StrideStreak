<?php

namespace App\Jobs;

use App\Services\LeagueService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

class SnapshotLeagueRanksJob implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public function __construct()
    {
        $this->onQueue('default');
    }

    public function handle(LeagueService $leagueService): void
    {
        $leagueService->snapshotHourlyRanks();
    }
}
