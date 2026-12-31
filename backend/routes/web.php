<?php

use App\Http\Controllers\ChallengeShareLandingController;
use App\Http\Controllers\HealthController;
use App\Http\Controllers\MediaController;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::get('/health', [HealthController::class, 'show']);

Route::get('/media/{path}', [MediaController::class, 'show'])
    ->where('path', '.*');

Route::get('/c/{code}', [ChallengeShareLandingController::class, 'show'])
    ->where('code', '[A-Za-z0-9_-]+');
