<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\MonthStepsRequest;
use App\Http\Resources\StreakResource;
use App\Services\StreakService;

class StreakController extends Controller
{
    public function show(
        MonthStepsRequest $request,
        StreakService $streakService,
    ): StreakResource {
        return new StreakResource(
            $streakService->getStreakOverview(
                $request->user(),
                $request->resolvedMonth(),
            ),
        );
    }
}
