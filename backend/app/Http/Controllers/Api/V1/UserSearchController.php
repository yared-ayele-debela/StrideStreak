<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\SearchUsersRequest;
use App\Http\Resources\UserSummaryResource;
use App\Models\User;
use App\Services\BlockService;
use App\Services\FollowService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

class UserSearchController extends Controller
{
    public function __construct(
        private readonly FollowService $followService,
        private readonly BlockService $blockService,
    ) {}

    public function search(SearchUsersRequest $request): JsonResponse
    {
        $perPage = (int) ($request->validated('per_page') ?? 20);
        $paginator = $this->followService->searchUsers(
            $request->user(),
            (string) $request->validated('q'),
            $perPage,
        );

        return ApiResponse::cursorPaginated($paginator, UserSummaryResource::class);
    }

    public function suggested(Request $request): JsonResponse
    {
        $limit = min(20, max(1, (int) $request->query('limit', 20)));
        $users = $this->followService->suggestedUsers($request->user(), $limit);

        return response()->json([
            'data' => UserSummaryResource::collection($users),
        ]);
    }

    public function show(Request $request, User $user): UserSummaryResource
    {
        if ($this->blockService->isBlockedBetween($request->user(), $user)) {
            throw new NotFoundHttpException('User not found.');
        }

        $user->load('streak:id,user_id,current,longest');
        $this->followService->hydrateFollowStatuses($request->user(), collect([$user]));

        return new UserSummaryResource($user);
    }
}
