<?php

namespace App\Services;

use App\Events\PostCreated;
use App\Events\PostEngagementUpdated;
use App\Jobs\SendBatchedLikeNotificationJob;
use App\Models\AppNotification;
use App\Models\Comment;
use App\Models\CommentLike;
use App\Models\Follow;
use App\Models\Like;
use App\Models\Post;
use App\Models\User;
use Illuminate\Contracts\Pagination\CursorPaginator;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Core service for posts, Following & Discover feeds, likes, comments,
 * replies, visibility enforcement, and N+1-free batch hydration.
 */
class PostService
{
    public function __construct(
        private readonly BlockService $blockService,
        private readonly PostImageService $imageService,
        private readonly ContentModerationService $moderation,
        private readonly NotificationDispatcher $notifications,
    ) {}

    /**
     * Visibility rule:
     *  - Hidden if blocked in either direction
     *  - Owner can always view
     *  - Public post on public account -> visible to everyone
     *  - Followers-only post OR any post by a private account -> accepted followers only
     */
    public function canViewPost(User $viewer, Post $post): bool
    {
        $author = $post->relationLoaded('user') ? $post->user : $post->user()->first();
        if ($author === null) {
            return false;
        }

        if ($this->blockService->isBlockedBetween($viewer, $author)) {
            return false;
        }

        if ($viewer->id === $author->id) {
            return true;
        }

        $requiresFollow = $post->visibility === Post::VISIBILITY_FOLLOWERS
            || (bool) $author->is_private;

        if (! $requiresFollow) {
            return true;
        }

        return Follow::query()
            ->where('follower_id', $viewer->id)
            ->where('following_id', $author->id)
            ->where('status', Follow::STATUS_ACCEPTED)
            ->exists();
    }

    /**
     * Create a manual post (optional caption and/or multipart WebP-converted S3 image).
     *
     * @param  array{caption?: ?string, visibility?: string, type?: string, meta?: ?array<string, mixed>}  $data
     */
    public function createPost(User $author, array $data, ?UploadedFile $image = null): Post
    {
        $caption = isset($data['caption']) ? trim((string) $data['caption']) : null;
        if ($caption === '') {
            $caption = null;
        }

        if ($caption !== null) {
            $this->moderation->assertClean($caption, 'caption');
        }

        $imagePath = $image !== null ? $this->imageService->store($author, $image) : null;

        $post = Post::create([
            'user_id' => $author->id,
            'type' => $data['type'] ?? Post::TYPE_MANUAL,
            'caption' => $caption,
            'image_path' => $imagePath,
            'visibility' => $data['visibility'] ?? Post::VISIBILITY_PUBLIC,
            'meta' => $data['meta'] ?? null,
        ]);

        $post->load('user.streak:id,user_id,current,longest');
        $post->setAttribute('liked_by_me', false);

        event(new PostCreated($author, $post));

        return $post;
    }

    public function deletePost(Post $post): void
    {
        $imagePath = $post->image_path;
        $post->delete();
        $this->imageService->delete($imagePath);
    }

    /**
     * Cursor-paginated Following or Discover feed with zero N+1 queries.
     */
    public function getFeed(User $viewer, string $tab = 'following', int $perPage = 20): CursorPaginator
    {
        $blockedIds = $this->blockService->blockedUserIdsFor($viewer);

        if ($tab === 'discover') {
            return $this->getDiscoverFeed($viewer, $blockedIds, $perPage);
        }

        return $this->getFollowingFeed($viewer, $blockedIds, $perPage);
    }

    /**
     * Cursor-paginated posts for a specific user respecting blocks & privacy.
     */
    public function getUserPosts(User $viewer, User $target, int $perPage = 20): CursorPaginator
    {
        $canSeeFollowersOnly = $viewer->id === $target->id
            || Follow::query()
                ->where('follower_id', $viewer->id)
                ->where('following_id', $target->id)
                ->where('status', Follow::STATUS_ACCEPTED)
                ->exists();

        $paginator = Post::query()
            ->where('user_id', $target->id)
            ->when(! $canSeeFollowersOnly, fn ($q) => $q->where('visibility', Post::VISIBILITY_PUBLIC))
            ->with('user.streak:id,user_id,current,longest')
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->cursorPaginate($perPage);

        $this->hydrateLikedByMe($viewer, collect($paginator->items()));

        return $paginator;
    }

    /**
     * Idempotent like on a post with transactional count update, Reverb broadcast,
     * and debounced batched push notification.
     */
    public function likePost(User $actor, Post $post): Post
    {
        $created = false;

        $fresh = DB::transaction(function () use ($actor, $post, &$created): Post {
            $lockedPost = Post::query()->where('id', $post->id)->lockForUpdate()->firstOrFail();

            $exists = Like::query()
                ->where('user_id', $actor->id)
                ->where('post_id', $lockedPost->id)
                ->exists();

            if (! $exists) {
                Like::create([
                    'user_id' => $actor->id,
                    'post_id' => $lockedPost->id,
                ]);
                Post::where('id', $lockedPost->id)->increment('likes_count');
                $created = true;
            }

            return $lockedPost->fresh();
        });

        if ($created) {
            event(new PostEngagementUpdated(
                postId: $fresh->id,
                likesCount: $fresh->likes_count,
                commentsCount: $fresh->comments_count,
            ));

            if ($fresh->user_id !== $actor->id) {
                $batchKey = "post_like_batch_queued:{$fresh->id}";
                if (Cache::add($batchKey, true, now()->addSeconds(30))) {
                    SendBatchedLikeNotificationJob::dispatch($fresh->id)
                        ->onQueue('notifications');
                }
            }
        }

        $fresh->load('user.streak:id,user_id,current,longest');
        $fresh->setAttribute('liked_by_me', true);

        return $fresh;
    }

    /**
     * Idempotent unlike on a post with transactional count update & Reverb broadcast.
     */
    public function unlikePost(User $actor, Post $post): Post
    {
        $deleted = false;

        $fresh = DB::transaction(function () use ($actor, $post, &$deleted): Post {
            $lockedPost = Post::query()->where('id', $post->id)->lockForUpdate()->firstOrFail();

            $removed = Like::query()
                ->where('user_id', $actor->id)
                ->where('post_id', $lockedPost->id)
                ->delete();

            if ($removed > 0) {
                Post::where('id', $lockedPost->id)
                    ->where('likes_count', '>', 0)
                    ->decrement('likes_count');
                $deleted = true;
            }

            return $lockedPost->fresh();
        });

        if ($deleted) {
            event(new PostEngagementUpdated(
                postId: $fresh->id,
                likesCount: $fresh->likes_count,
                commentsCount: $fresh->comments_count,
            ));
        }

        $fresh->load('user.streak:id,user_id,current,longest');
        $fresh->setAttribute('liked_by_me', false);

        return $fresh;
    }

    /**
     * Create a top-level comment or 1-level reply, updating post count,
     * broadcasting via Reverb, and queueing comment/reply notification.
     */
    public function createComment(User $actor, Post $post, string $body, ?int $parentId = null): Comment
    {
        $cleanBody = trim($body);
        $this->moderation->assertClean($cleanBody, 'body');

        $parent = null;
        if ($parentId !== null) {
            $parent = Comment::query()
                ->with('user')
                ->where('id', $parentId)
                ->where('post_id', $post->id)
                ->first();

            if ($parent === null) {
                throw ValidationException::withMessages([
                    'parent_id' => ['The selected parent comment does not belong to this post.'],
                ]);
            }

            // Enforce strictly one level of replies.
            if ($parent->parent_id !== null) {
                throw ValidationException::withMessages([
                    'parent_id' => ['Replies can only be nested one level deep.'],
                ]);
            }
        }

        /** @var array{comment: Comment, post: Post} $result */
        $result = DB::transaction(function () use ($actor, $post, $cleanBody, $parent): array {
            $lockedPost = Post::query()->where('id', $post->id)->lockForUpdate()->firstOrFail();

            $comment = Comment::create([
                'user_id' => $actor->id,
                'post_id' => $lockedPost->id,
                'parent_id' => $parent?->id,
                'body' => $cleanBody,
            ]);

            Post::where('id', $lockedPost->id)->increment('comments_count');

            return [
                'comment' => $comment,
                'post' => $lockedPost->fresh('user'),
            ];
        });

        $comment = $result['comment'];
        $freshPost = $result['post'];

        event(new PostEngagementUpdated(
            postId: $freshPost->id,
            likesCount: $freshPost->likes_count,
            commentsCount: $freshPost->comments_count,
        ));

        // Dispatch notification (reply -> parent comment author; top-level -> post author).
        if ($parent !== null && $parent->user_id !== $actor->id) {
            $parentAuthor = $parent->user;
            if ($parentAuthor !== null && ! $this->blockService->isBlockedBetween($actor, $parentAuthor)) {
                $this->notifications->send(
                    recipient: $parentAuthor,
                    type: AppNotification::TYPE_COMMENT_REPLY,
                    title: 'New reply',
                    body: "{$actor->name} replied to your comment: \"{$cleanBody}\"",
                    actor: $actor,
                    data: ['post_id' => $freshPost->id, 'comment_id' => $comment->id, 'parent_id' => $parent->id],
                );
            }
        } elseif ($parent === null && $freshPost->user_id !== $actor->id) {
            $postAuthor = $freshPost->user;
            if ($postAuthor !== null && ! $this->blockService->isBlockedBetween($actor, $postAuthor)) {
                $this->notifications->send(
                    recipient: $postAuthor,
                    type: AppNotification::TYPE_POST_COMMENT,
                    title: 'New comment',
                    body: "{$actor->name} commented on your post: \"{$cleanBody}\"",
                    actor: $actor,
                    data: ['post_id' => $freshPost->id, 'comment_id' => $comment->id],
                );
            }
        }

        $comment->load('user.streak:id,user_id,current,longest');
        $comment->setAttribute('liked_by_me', false);
        $comment->setAttribute('replies_count', 0);
        $comment->setRelation('replies', collect());

        return $comment;
    }

    /**
     * Delete a comment (and any cascading child replies), keeping posts.comments_count exact.
     */
    public function deleteComment(Comment $comment): void
    {
        $freshPost = DB::transaction(function () use ($comment): Post {
            $lockedPost = Post::query()->where('id', $comment->post_id)->lockForUpdate()->firstOrFail();
            $childCount = $comment->parent_id === null
                ? Comment::where('parent_id', $comment->id)->count()
                : 0;
            $decrementBy = 1 + $childCount;

            $comment->delete();

            $nextCount = max(0, $lockedPost->comments_count - $decrementBy);
            $lockedPost->update(['comments_count' => $nextCount]);

            return $lockedPost->fresh();
        });

        event(new PostEngagementUpdated(
            postId: $freshPost->id,
            likesCount: $freshPost->likes_count,
            commentsCount: $freshPost->comments_count,
        ));
    }

    /**
     * Idempotent like on a comment.
     */
    public function likeComment(User $actor, Comment $comment): Comment
    {
        $fresh = DB::transaction(function () use ($actor, $comment): Comment {
            $locked = Comment::query()->where('id', $comment->id)->lockForUpdate()->firstOrFail();

            $exists = CommentLike::query()
                ->where('user_id', $actor->id)
                ->where('comment_id', $locked->id)
                ->exists();

            if (! $exists) {
                CommentLike::create([
                    'user_id' => $actor->id,
                    'comment_id' => $locked->id,
                ]);
                Comment::where('id', $locked->id)->increment('likes_count');
            }

            return $locked->fresh();
        });

        $fresh->load('user.streak:id,user_id,current,longest');
        $fresh->setAttribute('liked_by_me', true);

        return $fresh;
    }

    /**
     * Idempotent unlike on a comment.
     */
    public function unlikeComment(User $actor, Comment $comment): Comment
    {
        $fresh = DB::transaction(function () use ($actor, $comment): Comment {
            $locked = Comment::query()->where('id', $comment->id)->lockForUpdate()->firstOrFail();

            $removed = CommentLike::query()
                ->where('user_id', $actor->id)
                ->where('comment_id', $locked->id)
                ->delete();

            if ($removed > 0) {
                Comment::where('id', $locked->id)
                    ->where('likes_count', '>', 0)
                    ->decrement('likes_count');
            }

            return $locked->fresh();
        });

        $fresh->load('user.streak:id,user_id,current,longest');
        $fresh->setAttribute('liked_by_me', false);

        return $fresh;
    }

    /**
     * Cursor-paginated top-level comments with up to 2 replies each, replies_count,
     * and batched liked_by_me — strictly constant query count (no N+1).
     */
    public function getComments(User $viewer, Post $post, int $perPage = 20): CursorPaginator
    {
        $blockedIds = $this->blockService->blockedUserIdsFor($viewer);

        $paginator = Comment::query()
            ->where('post_id', $post->id)
            ->whereNull('parent_id')
            ->when($blockedIds !== [], fn ($q) => $q->whereNotIn('user_id', $blockedIds))
            ->with('user.streak:id,user_id,current,longest')
            ->withCount([
                'replies as replies_count' => fn ($q) => $q->when(
                    $blockedIds !== [],
                    fn ($sub) => $sub->whereNotIn('user_id', $blockedIds),
                ),
            ])
            ->orderBy('id')
            ->cursorPaginate($perPage);

        /** @var Collection<int, Comment> $topComments */
        $topComments = collect($paginator->items());
        if ($topComments->isEmpty()) {
            return $paginator;
        }

        $topIds = $topComments->pluck('id')->all();

        // Batch-load replies for the current page's top-level comments in 1 query.
        $allReplies = Comment::query()
            ->whereIn('parent_id', $topIds)
            ->when($blockedIds !== [], fn ($q) => $q->whereNotIn('user_id', $blockedIds))
            ->with('user.streak:id,user_id,current,longest')
            ->orderBy('id')
            ->get()
            ->groupBy('parent_id');

        $visibleReplies = collect();
        foreach ($topComments as $comment) {
            $preview = ($allReplies->get($comment->id) ?? collect())->take(2)->values();
            $comment->setRelation('replies', $preview);
            $visibleReplies = $visibleReplies->merge($preview);
        }

        $this->hydrateCommentLikes($viewer, $topComments->merge($visibleReplies));

        return $paginator;
    }

    /**
     * Cursor-paginated replies for a single top-level comment.
     */
    public function getReplies(User $viewer, Comment $parentComment, int $perPage = 20): CursorPaginator
    {
        $blockedIds = $this->blockService->blockedUserIdsFor($viewer);

        $paginator = Comment::query()
            ->where('parent_id', $parentComment->id)
            ->when($blockedIds !== [], fn ($q) => $q->whereNotIn('user_id', $blockedIds))
            ->with('user.streak:id,user_id,current,longest')
            ->orderBy('id')
            ->cursorPaginate($perPage);

        $this->hydrateCommentLikes($viewer, collect($paginator->items()));

        return $paginator;
    }

    /**
     * Batch-hydrate `liked_by_me` on a collection of posts in 1 query.
     *
     * @param  Collection<int, Post>  $posts
     */
    public function hydrateLikedByMe(User $viewer, Collection $posts): void
    {
        if ($posts->isEmpty()) {
            return;
        }

        $likedPostIds = Like::query()
            ->where('user_id', $viewer->id)
            ->whereIn('post_id', $posts->pluck('id')->all())
            ->pluck('post_id')
            ->flip();

        foreach ($posts as $post) {
            $post->setAttribute('liked_by_me', $likedPostIds->has($post->id));
        }
    }

    /**
     * @param  list<int>  $blockedIds
     */
    private function getFollowingFeed(User $viewer, array $blockedIds, int $perPage): CursorPaginator
    {
        $followingIds = Follow::query()
            ->where('follower_id', $viewer->id)
            ->where('status', Follow::STATUS_ACCEPTED)
            ->pluck('following_id')
            ->all();

        $authorIds = array_values(array_diff(
            array_unique([$viewer->id, ...$followingIds]),
            $blockedIds,
        ));

        $paginator = Post::query()
            ->select('posts.*')
            ->join('users', 'users.id', '=', 'posts.user_id')
            ->whereNull('users.deleted_at')
            ->whereIn('posts.user_id', $authorIds)
            ->with('user.streak:id,user_id,current,longest')
            ->orderByDesc('posts.created_at')
            ->orderByDesc('posts.id')
            ->cursorPaginate($perPage);

        $this->hydrateLikedByMe($viewer, collect($paginator->items()));

        return $paginator;
    }

    /**
     * Popular public posts from the last 7 days by public accounts, weighted by
     * likes + 2*comments with age decay, wrapped in a derived table so cursor
     * pagination works natively on both MySQL 8 and SQLite.
     *
     * @param  list<int>  $blockedIds
     */
    private function getDiscoverFeed(User $viewer, array $blockedIds, int $perPage): CursorPaginator
    {
        // Snap reference time to a 5-minute UTC bucket so scores stay stable across
        // cursor pagination requests, and scale to integer for exact MySQL/SQLite comparison.
        $nowEpoch = (int) (floor(now()->utc()->timestamp / 300) * 300);
        $nowUtc = \Carbon\CarbonImmutable::createFromTimestampUTC($nowEpoch)->toDateTimeString();
        $cutoff = now()->utc()->subDays(7)->toDateTimeString();
        $driver = DB::getDriverName();

        $scoreExpression = $driver === 'sqlite'
            ? 'CAST(ROUND(((posts.likes_count + (posts.comments_count * 2) + 1) * 10000.0) / (MAX((julianday(?) - julianday(posts.created_at)) * 24.0, 0.0) + 2.0)) AS INTEGER)'
            : 'CAST(ROUND(((posts.likes_count + (posts.comments_count * 2) + 1) * 10000.0) / (GREATEST(TIMESTAMPDIFF(HOUR, posts.created_at, ?), 0) + 2.0)) AS SIGNED)';

        $inner = DB::table('posts')
            ->join('users', 'users.id', '=', 'posts.user_id')
            ->where('posts.visibility', Post::VISIBILITY_PUBLIC)
            ->where('users.is_private', false)
            ->whereNull('users.deleted_at')
            ->where('posts.created_at', '>=', $cutoff)
            ->when($blockedIds !== [], fn ($q) => $q->whereNotIn('posts.user_id', $blockedIds))
            ->select('posts.*')
            ->selectRaw("{$scoreExpression} as discover_score", [$nowUtc]);

        $paginator = Post::query()
            ->fromSub($inner, 'posts')
            ->with('user.streak:id,user_id,current,longest')
            ->orderByDesc('discover_score')
            ->orderByDesc('id')
            ->cursorPaginate($perPage);

        $this->hydrateLikedByMe($viewer, collect($paginator->items()));

        return $paginator;
    }

    /**
     * @param  Collection<int, Comment>  $comments
     */
    private function hydrateCommentLikes(User $viewer, Collection $comments): void
    {
        if ($comments->isEmpty()) {
            return;
        }

        $likedIds = CommentLike::query()
            ->where('user_id', $viewer->id)
            ->whereIn('comment_id', $comments->pluck('id')->all())
            ->pluck('comment_id')
            ->flip();

        foreach ($comments as $comment) {
            $comment->setAttribute('liked_by_me', $likedIds->has($comment->id));
        }
    }
}
