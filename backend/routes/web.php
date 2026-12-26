<?php

use App\Http\Controllers\ChallengeShareLandingController;
use App\Http\Controllers\HealthController;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::get('/health', [HealthController::class, 'show']);

Route::get('/c/{code}', [ChallengeShareLandingController::class, 'show'])
    ->where('code', '[A-Za-z0-9_-]+');
