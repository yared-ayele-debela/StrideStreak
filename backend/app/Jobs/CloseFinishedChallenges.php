<?php

namespace App\Jobs;

use App\Services\ChallengeService;
use Carbon\CarbonImmutable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

/**
 * Hourly idempotent job that activates due group challenges, expires 48h invites,
 * and completes finished challenges with winner/tie awards and push notifications.
 */
class CloseFinishedChallenges implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public function __construct(
        public readonly ?string $atIso = null,
    ) {
        $this->onQueue('long');
    }

    public function handle(ChallengeService $challengeService): void
    {
        $at = $this->atIso !== null ? CarbonImmutable::parse($this->atIso)->utc() : null;
        $challengeService->processLifecycle($at);
    }
}
