<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Badge;
use App\Models\Follow;
use App\Models\User;
use App\Models\UserBadge;
use App\Services\BadgeService;
use App\Services\BlockService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

class BadgeController extends Controller
{
    public function __construct(
        private readonly BadgeService $badgeService,
        private readonly BlockService $blockService,
    ) {}

    /**
     * GET /api/v1/badges
     */
    public function index(Request $request): JsonResponse
    {
        return response()->json([
            'data' => $this->badgeService->allBadgesWithProgress($request->user()),
        ]);
    }

    /**
     * GET /api/v1/badges/unseen
     */
    public function unseen(Request $request): JsonResponse
    {
        $unseen = UserBadge::query()
            ->where('user_id', $request->user()->id)
            ->whereNull('seen_at')
            ->with('badge')
            ->orderBy('earned_at')
            ->get()
            ->map(fn (UserBadge $ub): array => [
                'id' => $ub->badge_id,
                'user_badge_id' => $ub->id,
                'key' => $ub->badge->key,
                'name' => $ub->badge->name,
                'description' => $ub->badge->description,
                'icon' => $ub->badge->icon,
                'tier' => $ub->badge->tier,
                'earned_at' => $ub->earned_at?->utc()->toIso8601ZuluString(),
            ])
            ->all();

        return response()->json([
            'data' => $unseen,
        ]);
    }

    /**
     * POST /api/v1/badges/{badge}/seen
     */
    public function markSeen(Request $request, Badge $badge): JsonResponse
    {
        $userBadge = UserBadge::query()
            ->where('user_id', $request->user()->id)
            ->where('badge_id', $badge->id)
            ->firstOrFail();

        if ($userBadge->seen_at === null) {
            $userBadge->update(['seen_at' => now()->utc()]);
        }

        return response()->json([
            'data' => [
                'id' => $badge->id,
                'key' => $badge->key,
                'seen_at' => $userBadge->fresh()->seen_at?->utc()->toIso8601ZuluString(),
            ],
        ]);
    }

    /**
     * GET /api/v1/users/{user}/badges
     */
    public function userBadges(Request $request, User $user): JsonResponse
    {
        if ($this->blockService->isBlockedBetween($request->user(), $user)) {
            throw new NotFoundHttpException('User not found.');
        }

        if ($user->is_private && $request->user()->id !== $user->id) {
            Gate::forUser($request->user())->authorize('viewConnections', [Follow::class, $user]);
        }

        $earned = UserBadge::query()
            ->where('user_id', $user->id)
            ->with('badge')
            ->orderByDesc('earned_at')
            ->get()
            ->map(fn (UserBadge $ub): array => [
                'id' => $ub->badge_id,
                'key' => $ub->badge->key,
                'name' => $ub->badge->name,
                'description' => $ub->badge->description,
                'icon' => $ub->badge->icon,
                'tier' => $ub->badge->tier,
                'earned_at' => $ub->earned_at?->utc()->toIso8601ZuluString(),
            ])
            ->all();

        return response()->json([
            'data' => $earned,
        ]);
    }
}
