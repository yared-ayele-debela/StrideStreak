<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\FollowRequestResource;
use App\Http\Resources\UserSummaryResource;
use App\Models\Follow;
use App\Models\User;
use App\Services\BlockService;
use App\Services\FollowService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

class FollowController extends Controller
{
    public function __construct(
        private readonly FollowService $followService,
        private readonly BlockService $blockService,
    ) {}

    public function follow(Request $request, User $user): JsonResponse
    {
        $follow = $this->followService->follow($request->user(), $user);

        return response()->json([
            'data' => [
                'id' => $follow->id,
                'user_id' => $user->id,
                'status' => $follow->status,
            ],
        ], $follow->wasRecentlyCreated ? 201 : 200);
    }

    public function unfollow(Request $request, User $user): Response
    {
        $this->followService->unfollow($request->user(), $user);

        return response()->noContent();
    }

    public function incomingRequests(Request $request): JsonResponse
    {
        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));
        $blockedIds = $this->blockService->blockedUserIdsFor($request->user());

        $paginator = Follow::query()
            ->where('following_id', $request->user()->id)
            ->where('status', Follow::STATUS_PENDING)
            ->when($blockedIds !== [], fn ($q) => $q->whereNotIn('follower_id', $blockedIds))
            ->with('follower.streak:id,user_id,current,longest')
            ->orderByDesc('id')
            ->cursorPaginate($perPage);

        $followers = collect($paginator->items())
            ->map(fn (Follow $follow): ?User => $follow->follower)
            ->filter()
            ->values();
        $this->followService->hydrateFollowStatuses($request->user(), $followers);

        return ApiResponse::cursorPaginated($paginator, FollowRequestResource::class);
    }

    public function acceptRequest(Request $request, Follow $followRequest): JsonResponse
    {
        Gate::forUser($request->user())->authorize('accept', $followRequest);

        $accepted = $this->followService->acceptRequest($request->user(), $followRequest);

        return response()->json([
            'data' => [
                'id' => $accepted->id,
                'follower_id' => $accepted->follower_id,
                'status' => $accepted->status,
            ],
        ]);
    }

    public function declineRequest(Request $request, Follow $followRequest): Response
    {
        Gate::forUser($request->user())->authorize('decline', $followRequest);

        $this->followService->declineRequest($followRequest);

        return response()->noContent();
    }

    public function followers(Request $request, User $user): JsonResponse
    {
        if ($this->blockService->isBlockedBetween($request->user(), $user)) {
            throw new NotFoundHttpException('User not found.');
        }

        Gate::forUser($request->user())->authorize('viewConnections', [Follow::class, $user]);

        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));
        $paginator = $this->followService->getFollowers($request->user(), $user, $perPage);

        return ApiResponse::cursorPaginated($paginator, UserSummaryResource::class);
    }

    public function following(Request $request, User $user): JsonResponse
    {
        if ($this->blockService->isBlockedBetween($request->user(), $user)) {
            throw new NotFoundHttpException('User not found.');
        }

        Gate::forUser($request->user())->authorize('viewConnections', [Follow::class, $user]);

        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));
        $paginator = $this->followService->getFollowing($request->user(), $user, $perPage);

        return ApiResponse::cursorPaginated($paginator, UserSummaryResource::class);
    }
}
