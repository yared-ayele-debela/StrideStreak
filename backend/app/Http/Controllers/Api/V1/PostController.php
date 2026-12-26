<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\StorePostRequest;
use App\Http\Resources\PostResource;
use App\Models\Follow;
use App\Models\Post;
use App\Models\User;
use App\Services\BlockService;
use App\Services\PostService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

class PostController extends Controller
{
    public function __construct(
        private readonly PostService $postService,
        private readonly BlockService $blockService,
    ) {}

    public function store(StorePostRequest $request): JsonResponse
    {
        $post = $this->postService->createPost(
            author: $request->user(),
            data: $request->validated(),
            image: $request->file('image'),
        );

        return (new PostResource($post))
            ->response()
            ->setStatusCode(201);
    }

    public function show(Request $request, Post $post): PostResource
    {
        $post->load('user.streak:id,user_id,current,longest');

        if ($this->blockService->isBlockedBetween($request->user(), $post->user)) {
            throw new NotFoundHttpException('Post not found.');
        }

        Gate::forUser($request->user())->authorize('view', $post);

        $this->postService->hydrateLikedByMe($request->user(), collect([$post]));

        return new PostResource($post);
    }

    public function destroy(Request $request, Post $post): Response
    {
        Gate::forUser($request->user())->authorize('delete', $post);

        $this->postService->deletePost($post);

        return response()->noContent();
    }

    public function userPosts(Request $request, User $user): JsonResponse
    {
        if ($this->blockService->isBlockedBetween($request->user(), $user)) {
            throw new NotFoundHttpException('User not found.');
        }

        // Private profile posts are visible only to self or accepted followers.
        if ($user->is_private && $request->user()->id !== $user->id) {
            Gate::forUser($request->user())->authorize('viewConnections', [Follow::class, $user]);
        }

        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));
        $paginator = $this->postService->getUserPosts($request->user(), $user, $perPage);

        return ApiResponse::cursorPaginated($paginator, PostResource::class);
    }

    public function like(Request $request, Post $post): PostResource
    {
        $post->load('user');

        if ($this->blockService->isBlockedBetween($request->user(), $post->user)) {
            throw new NotFoundHttpException('Post not found.');
        }

        Gate::forUser($request->user())->authorize('view', $post);

        $fresh = $this->postService->likePost($request->user(), $post);

        return new PostResource($fresh);
    }

    public function unlike(Request $request, Post $post): PostResource
    {
        $post->load('user');

        if ($this->blockService->isBlockedBetween($request->user(), $post->user)) {
            throw new NotFoundHttpException('Post not found.');
        }

        Gate::forUser($request->user())->authorize('view', $post);

        $fresh = $this->postService->unlikePost($request->user(), $post);

        return new PostResource($fresh);
    }
}
