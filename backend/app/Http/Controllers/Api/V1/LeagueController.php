<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\LeagueHistoryResource;
use App\Models\League;
use App\Models\LeagueMember;
use App\Services\LeagueService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class LeagueController extends Controller
{
    public function __construct(
        private readonly LeagueService $leagueService,
    ) {}

    public function current(Request $request): JsonResponse
    {
        $payload = $this->leagueService->getCurrentLeagueForUser($request->user());

        if ($payload === null) {
            $tier = $this->leagueService->resolveUserTier($request->user());
            $weeklySteps = $this->leagueService->validatedWeeklySteps($request->user());

            return response()->json([
                'data' => null,
                'meta' => [
                    'joined' => false,
                    'min_steps_to_join' => LeagueService::MIN_JOIN_STEPS,
                    'current_weekly_steps' => $weeklySteps,
                    'steps_remaining_to_join' => max(0, LeagueService::MIN_JOIN_STEPS - $weeklySteps),
                    'current_tier' => [
                        'id' => $tier->id,
                        'key' => $tier->key,
                        'name' => $tier->name,
                        'rank_order' => $tier->rank_order,
                    ],
                ],
            ]);
        }

        return response()->json([
            'data' => $payload,
        ]);
    }

    public function history(Request $request): JsonResponse
    {
        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));

        $paginator = LeagueMember::query()
            ->where('user_id', $request->user()->id)
            ->whereNotNull('final_rank')
            ->with('league.leagueTier')
            ->orderByDesc('id')
            ->cursorPaginate($perPage);

        return ApiResponse::cursorPaginated($paginator, LeagueHistoryResource::class);
    }

    public function latestUnseenResult(Request $request): JsonResponse
    {
        $unseen = LeagueMember::query()
            ->where('user_id', $request->user()->id)
            ->whereNotNull('final_rank')
            ->whereNull('result_seen_at')
            ->whereHas('league', fn ($q) => $q->where('status', League::STATUS_CLOSED))
            ->with('league.leagueTier')
            ->orderByDesc('id')
            ->first();

        if ($unseen === null) {
            return response()->json(['data' => null]);
        }

        $currentTier = $this->leagueService->resolveUserTier($request->user()->fresh());

        return response()->json([
            'data' => [
                ...(new LeagueHistoryResource($unseen))->resolve(),
                'new_tier' => [
                    'key' => $currentTier->key,
                    'name' => $currentTier->name,
                    'rank_order' => $currentTier->rank_order,
                ],
            ],
        ]);
    }

    public function markResultSeen(Request $request, LeagueMember $leagueMember): JsonResponse
    {
        if ($leagueMember->user_id !== $request->user()->id) {
            abort(403, 'You may only acknowledge your own league results.');
        }

        $leagueMember->update([
            'result_seen_at' => $leagueMember->result_seen_at ?? now()->utc(),
        ]);

        return response()->json([
            'data' => new LeagueHistoryResource($leagueMember->fresh()->load('league.leagueTier')),
        ]);
    }
}
