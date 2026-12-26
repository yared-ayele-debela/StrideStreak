<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Follow;
use App\Models\Post;
use App\Models\User;
use App\Models\UserBadge;
use App\Services\BlockService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

class PublicProfileController extends Controller
{
    public function __construct(
        private readonly BlockService $blockService,
    ) {}

    /**
     * GET /api/v1/users/{user}/profile
     *
     * Blocked users -> 404.
     * Private profile viewed by non-follower -> minimal locked payload.
     * Public profile / self / accepted follower -> full profile with streak, total_steps,
     * counts, post_count, top 6 badges, and follow/block state.
     */
    public function show(Request $request, User $user): JsonResponse
    {
        $viewer = $request->user();

        if ($this->blockService->isBlockedBetween($viewer, $user)) {
            throw new NotFoundHttpException('User not found.');
        }

        $isSelf = $viewer->id === $user->id;
        $followRow = $isSelf
            ? null
            : Follow::query()
                ->where('follower_id', $viewer->id)
                ->where('following_id', $user->id)
                ->first();

        $followStatus = $isSelf
            ? 'self'
            : match ($followRow?->status) {
                Follow::STATUS_ACCEPTED => 'following',
                Follow::STATUS_PENDING => 'pending',
                default => 'none',
            };
        $isFollowing = $followStatus === 'following';

        $isLocked = (bool) $user->is_private && ! $isSelf && ! $isFollowing;

        if ($isLocked) {
            return response()->json([
                'data' => [
                    'id' => $user->id,
                    'avatar_url' => $user->resolvedAvatarUrl(),
                    'username' => $user->username,
                    'name' => $user->name,
                    'followers_count' => (int) ($user->followers_count ?? 0),
                    'following_count' => (int) ($user->following_count ?? 0),
                    'is_following' => false,
                    'follow_status' => $followStatus,
                    'is_blocked' => false,
                    'is_private' => true,
                    'locked' => true,
                ],
            ]);
        }

        $user->load('streak:id,user_id,current,longest');

        $postCount = Post::where('user_id', $user->id)->count();

        $topBadges = UserBadge::query()
            ->where('user_id', $user->id)
            ->with('badge')
            ->orderByDesc('earned_at')
            ->limit(6)
            ->get()
            ->map(fn (UserBadge $ub): array => [
                'id' => $ub->badge_id,
                'key' => $ub->badge->key,
                'name' => $ub->badge->name,
                'icon' => $ub->badge->icon,
                'tier' => $ub->badge->tier,
                'earned_at' => $ub->earned_at?->utc()->toIso8601ZuluString(),
            ])
            ->all();

        return response()->json([
            'data' => [
                'id' => $user->id,
                'avatar_url' => $user->resolvedAvatarUrl(),
                'name' => $user->name,
                'username' => $user->username,
                'bio' => $user->bio,
                'streak' => [
                    'current' => (int) ($user->streak?->current ?? 0),
                    'longest' => (int) ($user->streak?->longest ?? 0),
                ],
                'total_steps' => (int) ($user->total_steps ?? 0),
                'followers_count' => (int) ($user->followers_count ?? 0),
                'following_count' => (int) ($user->following_count ?? 0),
                'post_count' => $postCount,
                'top_badges' => $topBadges,
                'is_following' => $isFollowing,
                'follow_status' => $followStatus,
                'is_blocked' => false,
                'is_private' => (bool) $user->is_private,
                'locked' => false,
            ],
        ]);
    }
}
