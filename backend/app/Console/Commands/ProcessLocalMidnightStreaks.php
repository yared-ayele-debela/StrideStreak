<?php

namespace App\Console\Commands;

use App\Models\User;
use App\Services\StreakService;
use Carbon\CarbonImmutable;
use Illuminate\Console\Command;

/**
 * Hourly command that finalizes the previous local day for every user whose
 * local clock just crossed midnight — including DST spring-forward transitions
 * where 00:00 may be skipped directly to 01:00.
 */
class ProcessLocalMidnightStreaks extends Command
{
    protected $signature = 'streaks:process-midnight';

    protected $description = 'Finalize yesterday\'s streak for users whose local time just passed midnight';

    public function handle(StreakService $streakService): int
    {
        $nowUtc = CarbonImmutable::now('UTC');
        $processed = 0;

        User::query()->chunkById(200, function ($users) use ($streakService, $nowUtc, &$processed): void {
            foreach ($users as $user) {
                $tz = $user->timezone ?: 'UTC';
                $localNow = $nowUtc->setTimezone($tz);

                // Run during the 00:xx hour, OR during 01:xx if a DST spring-forward
                // skipped 00:00 (meaning 1 hour ago was still yesterday's calendar date).
                $justPassedMidnight = $localNow->hour === 0
                    || ($localNow->hour === 1 && $localNow->subHour()->toDateString() !== $localNow->toDateString());

                if (! $justPassedMidnight) {
                    continue;
                }

                $yesterday = $localNow->subDay()->toDateString();
                $streakService->processDay($user, $yesterday);
                $processed++;
            }
        });

        $this->info("Processed midnight streaks for {$processed} users.");

        return self::SUCCESS;
    }
}
