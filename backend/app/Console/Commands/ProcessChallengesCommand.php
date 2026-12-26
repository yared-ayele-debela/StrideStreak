<?php

namespace App\Console\Commands;

use App\Services\ChallengeService;
use Illuminate\Console\Command;

class ProcessChallengesCommand extends Command
{
    protected $signature = 'challenges:process';

    protected $description = 'Activate due group challenges, expire 48h invites, and complete finished challenges.';

    public function handle(ChallengeService $challengeService): int
    {
        $stats = $challengeService->processLifecycle();

        $this->info(sprintf(
            'Challenges processed: %d activated, %d expired invites, %d completed.',
            $stats['activated'],
            $stats['expired_invites'],
            $stats['completed'],
        ));

        return self::SUCCESS;
    }
}
