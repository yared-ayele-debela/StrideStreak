<?php

use App\Services\BlockService;
use App\Services\ChallengeService;
use App\Services\CheerService;
use App\Services\FollowService;
use App\Services\HomeSummaryService;
use App\Services\LeaderboardService;
use App\Services\LeagueService;
use App\Services\NotificationService;
use App\Services\PolylineService;
use App\Services\PostService;
use App\Services\StepService;
use App\Services\StepValidationService;
use App\Services\StreakService;

return [
    /*
    |--------------------------------------------------------------------------
    | Octane Server (frankenphp | swoole | roadrunner)
    |--------------------------------------------------------------------------
    */
    'server' => env('OCTANE_SERVER', 'frankenphp'),

    'https' => (bool) env('OCTANE_HTTPS', false),

    /*
    |--------------------------------------------------------------------------
    | Octane Listeners & Worker Lifecycle
    |--------------------------------------------------------------------------
    */
    'listeners' => [],

    /*
    |--------------------------------------------------------------------------
    | Services Warmed on Worker Boot (stateless singletons)
    |--------------------------------------------------------------------------
    */
    'warm' => [
        StepService::class,
        StepValidationService::class,
        StreakService::class,
        HomeSummaryService::class,
        FollowService::class,
        BlockService::class,
        PostService::class,
        LeagueService::class,
        LeaderboardService::class,
        ChallengeService::class,
        CheerService::class,
        NotificationService::class,
        PolylineService::class,
    ],

    /*
    |--------------------------------------------------------------------------
    | Request-Scoped Services Flushed Between Requests
    |--------------------------------------------------------------------------
    */
    'flush' => [],

    /*
    |--------------------------------------------------------------------------
    | Swoole / FrankenPHP Resource Limits
    |--------------------------------------------------------------------------
    */
    'max_execution_time' => 30,

    'garbage' => 50,

    'swoole' => [
        'options' => [
            'package_max_length' => 12 * 1024 * 1024, // 12 MB matching LimitRequestSize
            'buffer_output_size' => 8 * 1024 * 1024,
            'max_request' => 1000,
        ],
    ],
];
