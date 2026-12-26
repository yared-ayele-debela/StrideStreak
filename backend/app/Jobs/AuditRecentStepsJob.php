<?php

namespace App\Jobs;

use App\Models\User;
use App\Services\StepValidationService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

/**
 * Deeper nightly anti-cheat audit running across active users' last 7 days of
 * synced steps and hourly batches.
 */
class AuditRecentStepsJob implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public function __construct()
    {
        $this->onQueue('long');
    }

    public function handle(StepValidationService $validationService): void
    {
        User::query()->chunkById(200, function ($users) use ($validationService): void {
            foreach ($users as $user) {
                $validationService->auditLastSevenDays($user);
            }
        });
    }
}
