<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\StoreCommentRequest;
use App\Http\Resources\CommentResource;
use App\Models\Comment;
use App\Models\Post;
use App\Services\BlockService;
use App\Services\PostService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

class CommentController extends Controller
{
    public function __construct(
        private readonly PostService $postService,
        private readonly BlockService $blockService,
    ) {}

    public function index(Request $request, Post $post): JsonResponse
    {
        $post->load('user');

        if ($this->blockService->isBlockedBetween($request->user(), $post->user)) {
            throw new NotFoundHttpException('Post not found.');
        }

        Gate::forUser($request->user())->authorize('view', $post);

        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));
        $paginator = $this->postService->getComments($request->user(), $post, $perPage);

        return ApiResponse::cursorPaginated($paginator, CommentResource::class);
    }

    public function replies(Request $request, Comment $comment): JsonResponse
    {
        $comment->load('post.user');
        $post = $comment->post;

        if ($post === null || $this->blockService->isBlockedBetween($request->user(), $post->user)) {
            throw new NotFoundHttpException('Comment not found.');
        }

        Gate::forUser($request->user())->authorize('view', $post);

        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));
        $paginator = $this->postService->getReplies($request->user(), $comment, $perPage);

        return ApiResponse::cursorPaginated($paginator, CommentResource::class);
    }

    public function store(StoreCommentRequest $request, Post $post): JsonResponse
    {
        $post->load('user');

        if ($this->blockService->isBlockedBetween($request->user(), $post->user)) {
            throw new NotFoundHttpException('Post not found.');
        }

        Gate::forUser($request->user())->authorize('view', $post);

        $comment = $this->postService->createComment(
            actor: $request->user(),
            post: $post,
            body: (string) $request->validated('body'),
            parentId: $request->validated('parent_id'),
        );

        return (new CommentResource($comment))
            ->response()
            ->setStatusCode(201);
    }

    public function destroy(Request $request, Comment $comment): Response
    {
        Gate::forUser($request->user())->authorize('delete', $comment);

        $this->postService->deleteComment($comment);

        return response()->noContent();
    }

    public function like(Request $request, Comment $comment): CommentResource
    {
        $comment->load('post.user');
        $post = $comment->post;

        if ($post === null || $this->blockService->isBlockedBetween($request->user(), $post->user)) {
            throw new NotFoundHttpException('Comment not found.');
        }

        Gate::forUser($request->user())->authorize('view', $post);

        $fresh = $this->postService->likeComment($request->user(), $comment);

        return new CommentResource($fresh);
    }

    public function unlike(Request $request, Comment $comment): CommentResource
    {
        $comment->load('post.user');
        $post = $comment->post;

        if ($post === null || $this->blockService->isBlockedBetween($request->user(), $post->user)) {
            throw new NotFoundHttpException('Comment not found.');
        }

        Gate::forUser($request->user())->authorize('view', $post);

        $fresh = $this->postService->unlikeComment($request->user(), $comment);

        return new CommentResource($fresh);
    }
}
