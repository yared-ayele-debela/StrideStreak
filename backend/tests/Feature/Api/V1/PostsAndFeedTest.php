<?php

use App\Events\PostEngagementUpdated;
use App\Events\StreakMilestoneReached;
use App\Jobs\SendBatchedLikeNotificationJob;
use App\Jobs\SendFcmNotification;
use App\Models\AppNotification;
use App\Models\Comment;
use App\Models\DeviceToken;
use App\Models\Follow;
use App\Models\Post;
use App\Models\Streak;
use App\Models\User;
use App\Services\BlockService;
use App\Services\NotificationDispatcher;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;

it('uploads post image resized to max 1080px WebP on S3, enforces moderation, and deletes S3 image on post delete', function () {
    Storage::fake('s3');

    $owner = User::factory()->create(['username' => 'maya_posts']);
    $other = User::factory()->create();
    Streak::create(['user_id' => $owner->id, 'current' => 14, 'longest' => 21]);

    Sanctum::actingAs($owner);

    // Moderation hook rejects blocked words
    $this->postJson('/api/v1/posts', [
        'caption' => 'Check out this spamword right now!',
        'visibility' => 'public',
    ])->assertStatus(422)
        ->assertJsonPath('code', 'VALIDATION_ERROR')
        ->assertJsonStructure(['errors' => ['caption']]);

    // Upload oversized 2000x1200 JPEG -> scaled down to 1080x648 WebP on S3
    $photo = UploadedFile::fake()->image('trail.jpg', 2000, 1200);
    $created = $this->post('/api/v1/posts', [
        'caption' => 'Morning trail walk!',
        'image' => $photo,
        'visibility' => 'public',
    ], ['Accept' => 'application/json'])
        ->assertCreated()
        ->assertJsonPath('data.type', Post::TYPE_MANUAL)
        ->assertJsonPath('data.caption', 'Morning trail walk!')
        ->assertJsonPath('data.author.username', 'maya_posts')
        ->assertJsonPath('data.author.streak.current', 14)
        ->assertJsonPath('data.liked_by_me', false);

    $postId = $created->json('data.id');
    $imagePath = $created->json('data.image_path');

    expect($imagePath)->toStartWith("posts/{$owner->id}/")
        ->and($imagePath)->toEndWith('.webp');
    Storage::disk('s3')->assertExists($imagePath);

    $binary = Storage::disk('s3')->get($imagePath);
    $info = getimagesizefromstring($binary);
    expect($info[0])->toBe(1080)
        ->and($info[1])->toBe(648)
        ->and($info['mime'])->toBe('image/webp');

    // Non-owner cannot delete post -> 403
    Sanctum::actingAs($other);
    $this->deleteJson("/api/v1/posts/{$postId}")
        ->assertStatus(403)
        ->assertJsonPath('code', 'FORBIDDEN');

    // Owner deletes post -> 204 and S3 file removed
    Sanctum::actingAs($owner);
    $this->deleteJson("/api/v1/posts/{$postId}")->assertNoContent();
    Storage::disk('s3')->assertMissing($imagePath);
});

it('enforces the full feed and post visibility matrix: public, private, followers-only, and blocked', function () {
    $viewer = User::factory()->create(['is_private' => false]);
    $publicFollowed = User::factory()->create(['is_private' => false]);
    $publicStranger = User::factory()->create(['is_private' => false]);
    $privateUnfollowed = User::factory()->create(['is_private' => true]);
    $privateFollowed = User::factory()->create(['is_private' => true]);
    $blockedUser = User::factory()->create(['is_private' => false]);

    Follow::create(['follower_id' => $viewer->id, 'following_id' => $publicFollowed->id, 'status' => Follow::STATUS_ACCEPTED]);
    Follow::create(['follower_id' => $viewer->id, 'following_id' => $privateFollowed->id, 'status' => Follow::STATUS_ACCEPTED]);
    app(BlockService::class)->block($viewer, $blockedUser);

    $ownPost = Post::factory()->create(['user_id' => $viewer->id, 'visibility' => Post::VISIBILITY_PUBLIC]);
    $followedPublic = Post::factory()->create(['user_id' => $publicFollowed->id, 'visibility' => Post::VISIBILITY_PUBLIC]);
    $followedOnly = Post::factory()->followersOnly()->create(['user_id' => $publicFollowed->id]);
    $strangerPublic = Post::factory()->create(['user_id' => $publicStranger->id, 'visibility' => Post::VISIBILITY_PUBLIC, 'likes_count' => 15]);
    $strangerFollowersOnly = Post::factory()->followersOnly()->create(['user_id' => $publicStranger->id]);
    $privateUnfollowedPost = Post::factory()->create(['user_id' => $privateUnfollowed->id, 'visibility' => Post::VISIBILITY_PUBLIC]);
    $privateFollowedPost = Post::factory()->create(['user_id' => $privateFollowed->id, 'visibility' => Post::VISIBILITY_PUBLIC]);
    $blockedPost = Post::factory()->create(['user_id' => $blockedUser->id, 'visibility' => Post::VISIBILITY_PUBLIC, 'likes_count' => 50]);
    $oldDiscoverPost = Post::factory()->create([
        'user_id' => $publicStranger->id,
        'visibility' => Post::VISIBILITY_PUBLIC,
        'likes_count' => 100,
        'created_at' => now()->subDays(10),
    ]);

    Sanctum::actingAs($viewer);

    // Direct GET /posts/{id} visibility matrix
    $this->getJson("/api/v1/posts/{$strangerPublic->id}")->assertOk();
    $this->getJson("/api/v1/posts/{$followedOnly->id}")->assertOk();
    $this->getJson("/api/v1/posts/{$privateFollowedPost->id}")->assertOk();
    $this->getJson("/api/v1/posts/{$strangerFollowersOnly->id}")->assertStatus(403);
    $this->getJson("/api/v1/posts/{$privateUnfollowedPost->id}")->assertStatus(403);
    $this->getJson("/api/v1/posts/{$blockedPost->id}")->assertStatus(404);

    // Following feed: own + followed users (public & followers-only), excludes strangers/blocked
    $followingIds = collect(
        $this->getJson('/api/v1/feed?tab=following')->assertOk()->json('data')
    )->pluck('id')->all();

    expect($followingIds)->toContain($ownPost->id, $followedPublic->id, $followedOnly->id, $privateFollowedPost->id)
        ->and($followingIds)->not->toContain($strangerPublic->id, $strangerFollowersOnly->id, $privateUnfollowedPost->id, $blockedPost->id);

    // Discover feed: public posts from last 7 days by public accounts, excludes blocked, private, followers-only, and >7d old
    $discoverIds = collect(
        $this->getJson('/api/v1/feed?tab=discover')->assertOk()->json('data')
    )->pluck('id')->all();

    expect($discoverIds)->toContain($strangerPublic->id, $followedPublic->id, $ownPost->id)
        ->and($discoverIds)->not->toContain($followedOnly->id, $strangerFollowersOnly->id, $privateUnfollowedPost->id, $privateFollowedPost->id, $blockedPost->id, $oldDiscoverPost->id);
});

it('auto-creates a milestone post exactly once per milestone on StreakMilestoneReached', function () {
    $user = User::factory()->create(['is_private' => false]);

    event(new StreakMilestoneReached($user, 30, '2026-12-20'));
    // Duplicate fire for same milestone -> must NOT create a second post
    event(new StreakMilestoneReached($user, 30, '2026-12-20'));

    expect(Post::where('user_id', $user->id)->where('type', Post::TYPE_MILESTONE)->where('streak_days', 30)->count())
        ->toBe(1);
});

it('maintains like/comment count integrity, broadcasts Reverb updates, enforces 1-level replies & permissions, and sends batched push', function () {
    Event::fake([PostEngagementUpdated::class]);
    Queue::fake();

    $author = User::factory()->create(['name' => 'Alex Owner']);
    $sara = User::factory()->create(['name' => 'Sara']);
    $liam = User::factory()->create(['name' => 'Liam']);
    $bystander = User::factory()->create(['name' => 'Bystander']);

    DeviceToken::factory()->create(['user_id' => $author->id, 'token' => 'author-fcm']);
    DeviceToken::factory()->create(['user_id' => $sara->id, 'token' => 'sara-fcm']);

    $post = Post::factory()->create(['user_id' => $author->id]);

    // Idempotent like by Liam, then Sara
    Sanctum::actingAs($liam);
    $this->postJson("/api/v1/posts/{$post->id}/like")
        ->assertOk()
        ->assertJsonPath('data.likes_count', 1)
        ->assertJsonPath('data.liked_by_me', true);
    // Second like is idempotent -> count remains 1
    $this->postJson("/api/v1/posts/{$post->id}/like")
        ->assertOk()
        ->assertJsonPath('data.likes_count', 1);

    Sanctum::actingAs($sara);
    $this->postJson("/api/v1/posts/{$post->id}/like")
        ->assertOk()
        ->assertJsonPath('data.likes_count', 2);

    Event::assertDispatched(PostEngagementUpdated::class, fn (PostEngagementUpdated $e) =>
        $e->postId === $post->id && $e->likesCount === 2
    );
    Queue::assertPushedOn('notifications', SendBatchedLikeNotificationJob::class);

    // Run batched like notification job -> formats "Sara and 1 other liked your post"
    (new SendBatchedLikeNotificationJob($post->id))->handle(app(NotificationDispatcher::class));
    $likeNotif = AppNotification::where('user_id', $author->id)->where('type', AppNotification::TYPE_POST_LIKE)->first();
    expect($likeNotif)->not->toBeNull()
        ->and($likeNotif->body)->toBe('Sara and 1 other liked your post');
    Queue::assertPushedOn('notifications', SendFcmNotification::class, fn (SendFcmNotification $j) =>
        $j->token === 'author-fcm' && $j->body === 'Sara and 1 other liked your post'
    );

    // Top-level comment by Sara + 3 replies by Liam (1-level nesting only!)
    Sanctum::actingAs($sara);
    $commentResp = $this->postJson("/api/v1/posts/{$post->id}/comments", [
        'body' => 'Awesome pace today!',
    ])->assertCreated();
    $commentId = $commentResp->json('data.id');

    Sanctum::actingAs($liam);
    $reply1 = $this->postJson("/api/v1/posts/{$post->id}/comments", [
        'body' => 'Reply one!',
        'parent_id' => $commentId,
    ])->assertCreated();
    $reply1Id = $reply1->json('data.id');

    $this->postJson("/api/v1/posts/{$post->id}/comments", ['body' => 'Reply two!', 'parent_id' => $commentId])->assertCreated();
    $this->postJson("/api/v1/posts/{$post->id}/comments", ['body' => 'Reply three!', 'parent_id' => $commentId])->assertCreated();

    // Nesting a reply under a reply is rejected (422)
    $this->postJson("/api/v1/posts/{$post->id}/comments", [
        'body' => 'Nested too deep',
        'parent_id' => $reply1Id,
    ])->assertStatus(422)
        ->assertJsonStructure(['errors' => ['parent_id']]);

    expect($post->fresh()->comments_count)->toBe(4);

    // GET /posts/{id}/comments returns top-level with up to 2 preview replies & replies_count = 3
    $this->getJson("/api/v1/posts/{$post->id}/comments")
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.replies_count', 3)
        ->assertJsonCount(2, 'data.0.replies');

    // GET /comments/{id}/replies returns all 3 replies
    $this->getJson("/api/v1/comments/{$commentId}/replies")
        ->assertOk()
        ->assertJsonCount(3, 'data');

    // Comment like / unlike
    $this->postJson("/api/v1/comments/{$commentId}/like")
        ->assertOk()
        ->assertJsonPath('data.likes_count', 1)
        ->assertJsonPath('data.liked_by_me', true);
    $this->deleteJson("/api/v1/comments/{$commentId}/like")
        ->assertOk()
        ->assertJsonPath('data.likes_count', 0);

    // Bystander CANNOT delete Sara's comment -> 403
    Sanctum::actingAs($bystander);
    $this->deleteJson("/api/v1/comments/{$commentId}")->assertStatus(403);

    // Post owner CAN delete Sara's comment -> cascades 3 replies and decrements comments_count to 0!
    Sanctum::actingAs($author);
    $this->deleteJson("/api/v1/comments/{$commentId}")->assertNoContent();
    expect($post->fresh()->comments_count)->toBe(0)
        ->and(Comment::where('post_id', $post->id)->count())->toBe(0);
});

it('paginates discover and following feeds stably without N+1 queries', function () {
    $viewer = User::factory()->create();
    $authors = User::factory()->count(6)->create(['is_private' => false]);

    foreach ($authors as $idx => $author) {
        Streak::create(['user_id' => $author->id, 'current' => $idx + 3, 'longest' => $idx + 5]);
        Follow::create(['follower_id' => $viewer->id, 'following_id' => $author->id, 'status' => Follow::STATUS_ACCEPTED]);
        Post::factory()->count(2)->create([
            'user_id' => $author->id,
            'visibility' => Post::VISIBILITY_PUBLIC,
            'likes_count' => ($idx + 1) * 3,
            'comments_count' => $idx,
        ]);
    }

    Sanctum::actingAs($viewer);

    // Verify constant query budget on Following feed with 12 posts (no N+1)
    DB::flushQueryLog();
    DB::enableQueryLog();

    $p1 = $this->getJson('/api/v1/feed?tab=following&per_page=5')
        ->assertOk()
        ->assertJsonCount(5, 'data')
        ->assertJsonPath('meta.has_more', true);

    $queryCount = count(DB::getQueryLog());
    DB::disableQueryLog();

    // blocks + follows + posts + eager users + eager streaks + single batched likes query (+ optional last_seen)
    expect($queryCount)->toBeLessThanOrEqual(8);

    // Page 2 has zero overlapping post IDs
    $p2 = $this->getJson('/api/v1/feed?tab=following&per_page=5&cursor='.urlencode($p1->json('meta.next_cursor')))
        ->assertOk()
        ->assertJsonCount(5, 'data');
    expect(array_intersect(
        collect($p1->json('data'))->pluck('id')->all(),
        collect($p2->json('data'))->pluck('id')->all(),
    ))->toBe([]);

    // Discover cursor pagination stability
    $d1 = $this->getJson('/api/v1/feed?tab=discover&per_page=5')
        ->assertOk()
        ->assertJsonCount(5, 'data')
        ->assertJsonPath('meta.has_more', true);
    $d2 = $this->getJson('/api/v1/feed?tab=discover&per_page=5&cursor='.urlencode($d1->json('meta.next_cursor')))
        ->assertOk()
        ->assertJsonCount(5, 'data');
    expect(array_intersect(
        collect($d1->json('data'))->pluck('id')->all(),
        collect($d2->json('data'))->pluck('id')->all(),
    ))->toBe([]);
});
