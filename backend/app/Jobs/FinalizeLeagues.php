<?php

namespace App\Jobs;

use App\Services\LeagueService;
use Carbon\CarbonImmutable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

/**
 * Weekly Sunday 23:59 UTC closing job — queued, chunked, and idempotent.
 */
class FinalizeLeagues implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public function __construct(
        public readonly ?string $atIso = null,
    ) {
        $this->onQueue('long');
    }

    public function handle(LeagueService $leagueService): void
    {
        $at = $this->atIso !== null ? CarbonImmutable::parse($this->atIso)->utc() : null;
        $leagueService->finalizeWeek($at);
    }
}
