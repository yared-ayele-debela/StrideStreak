<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\LeaderboardService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class LeaderboardController extends Controller
{
    public function __construct(
        private readonly LeaderboardService $leaderboardService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        return $this->global($request);
    }

    public function friends(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'period' => ['sometimes', 'string', 'in:week,today'],
        ]);

        return response()->json([
            'data' => $this->leaderboardService->friendsLeaderboard(
                $request->user(),
                $validated['period'] ?? 'week',
            ),
        ]);
    }

    public function global(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'period' => ['sometimes', 'string', 'in:week,today'],
        ]);

        return response()->json([
            'data' => $this->leaderboardService->globalLeaderboard(
                $request->user(),
                $validated['period'] ?? 'week',
            ),
        ]);
    }
}
