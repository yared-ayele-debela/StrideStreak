<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

// Hourly streak finalization across all user timezones (with DST handling).
Schedule::command('streaks:process-midnight')
    ->hourly()
    ->withoutOverlapping();

// Hourly 20:00 user-local "streak at risk" push notification dispatcher.
Schedule::command('streaks:send-at-risk-pushes')
    ->hourly()
    ->withoutOverlapping();

Schedule::job(new \App\Jobs\AuditRecentStepsJob, 'long')->dailyAt('03:00')->timezone('UTC')->withoutOverlapping();
Schedule::job(new \App\Jobs\SnapshotLeagueRanksJob, 'default')->hourly()->withoutOverlapping();
Schedule::job(new \App\Jobs\FinalizeLeagues, 'long')->weeklyOn(0, '23:59')->timezone('UTC')->withoutOverlapping();
Schedule::command('challenges:process')->hourly()->withoutOverlapping();
