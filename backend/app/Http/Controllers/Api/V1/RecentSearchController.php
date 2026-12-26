<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\StoreRecentSearchRequest;
use App\Http\Resources\RecentSearchResource;
use App\Models\RecentSearch;
use App\Models\User;
use App\Services\BlockService;
use App\Services\FollowService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

class RecentSearchController extends Controller
{
    public function __construct(
        private readonly BlockService $blockService,
        private readonly FollowService $followService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $blockedIds = $this->blockService->blockedUserIdsFor($request->user());

        $items = RecentSearch::query()
            ->where('user_id', $request->user()->id)
            ->when($blockedIds !== [], fn ($q) => $q->where(function ($sub) use ($blockedIds): void {
                $sub->whereNull('searched_user_id')
                    ->orWhereNotIn('searched_user_id', $blockedIds);
            }))
            ->with('searchedUser.streak:id,user_id,current,longest')
            ->orderByDesc('updated_at')
            ->limit(20)
            ->get();

        $searchedUsers = $items->pluck('searchedUser')->filter()->values();
        $this->followService->hydrateFollowStatuses($request->user(), $searchedUsers);

        return response()->json([
            'data' => RecentSearchResource::collection($items),
        ]);
    }

    public function store(StoreRecentSearchRequest $request): JsonResponse
    {
        $data = $request->validated();
        $searchedUserId = $data['searched_user_id'] ?? null;
        $queryText = isset($data['query']) ? trim((string) $data['query']) : null;

        if ($searchedUserId !== null) {
            $target = User::findOrFail($searchedUserId);
            if ($this->blockService->isBlockedBetween($request->user(), $target)) {
                throw new NotFoundHttpException('User not found.');
            }

            $recent = RecentSearch::updateOrCreate(
                [
                    'user_id' => $request->user()->id,
                    'searched_user_id' => $searchedUserId,
                ],
                [
                    'query' => $queryText,
                    'updated_at' => now()->utc(),
                ],
            );
            $recent->touch();
            $recent->load('searchedUser.streak:id,user_id,current,longest');
            $this->followService->hydrateFollowStatuses($request->user(), collect([$recent->searchedUser])->filter());
        } else {
            $recent = RecentSearch::updateOrCreate(
                [
                    'user_id' => $request->user()->id,
                    'searched_user_id' => null,
                    'query' => $queryText,
                ],
                [
                    'updated_at' => now()->utc(),
                ],
            );
            $recent->touch();
        }

        return (new RecentSearchResource($recent))
            ->response()
            ->setStatusCode(201);
    }

    public function destroy(Request $request, RecentSearch $recentSearch): Response
    {
        if ($recentSearch->user_id !== $request->user()->id) {
            abort(403, 'You may only delete your own recent searches.');
        }

        $recentSearch->delete();

        return response()->noContent();
    }

    public function clear(Request $request): Response
    {
        RecentSearch::where('user_id', $request->user()->id)->delete();

        return response()->noContent();
    }
}
