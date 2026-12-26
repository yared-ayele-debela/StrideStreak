<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\StoreWalkRequest;
use App\Http\Resources\PostResource;
use App\Http\Resources\WalkResource;
use App\Models\Post;
use App\Models\Walk;
use App\Services\WalkService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

class WalkController extends Controller
{
    public function __construct(
        private readonly WalkService $walkService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));

        $paginator = Walk::query()
            ->where('user_id', $request->user()->id)
            ->orderByDesc('started_at')
            ->orderByDesc('id')
            ->cursorPaginate($perPage);

        return ApiResponse::cursorPaginated($paginator, WalkResource::class);
    }

    public function store(StoreWalkRequest $request): JsonResponse
    {
        $walk = $this->walkService->createWalk($request->user(), $request->validated());

        return (new WalkResource($walk, includeFullRoute: true))
            ->response()
            ->setStatusCode(201);
    }

    public function show(Request $request, Walk $walk): WalkResource
    {
        Gate::forUser($request->user())->authorize('view', $walk);

        return new WalkResource($walk, includeFullRoute: true);
    }

    public function destroy(Request $request, Walk $walk): Response
    {
        Gate::forUser($request->user())->authorize('delete', $walk);

        $walk->delete();

        return response()->noContent();
    }

    public function post(Request $request, Walk $walk): JsonResponse
    {
        Gate::forUser($request->user())->authorize('post', $walk);

        $validated = $request->validate([
            'caption' => ['sometimes', 'nullable', 'string', 'max:500'],
            'visibility' => ['sometimes', 'string', Rule::in([Post::VISIBILITY_PUBLIC, Post::VISIBILITY_FOLLOWERS])],
        ]);

        $post = $this->walkService->createPostFromWalk($request->user(), $walk, $validated);

        return (new PostResource($post))
            ->response()
            ->setStatusCode(201);
    }

    public function stats(Request $request): JsonResponse
    {
        return response()->json([
            'data' => $this->walkService->statsForUser($request->user()),
        ]);
    }
}
