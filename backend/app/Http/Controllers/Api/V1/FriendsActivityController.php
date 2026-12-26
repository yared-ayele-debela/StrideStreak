<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Services\CheerService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class FriendsActivityController extends Controller
{
    /**
     * GET /api/v1/friends/walking-now
     */
    public function walkingNow(Request $request, CheerService $cheerService): JsonResponse
    {
        $limit = min(50, max(1, (int) $request->query('limit', 15)));
        $friends = $cheerService->friendsWalkingNow($request->user(), $limit);

        return response()->json([
            'data' => $friends->all(),
        ]);
    }
}
