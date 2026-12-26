<?php

use App\Events\BadgeEarned;
use App\Events\ChallengeWon;
use App\Events\LeaguePromoted;
use App\Events\StreakMilestoneReached;
use App\Models\AppNotification;
use App\Models\Badge;
use App\Models\Challenge;
use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\League;
use App\Models\LeagueMember;
use App\Models\LeagueTier;
use App\Models\Post;
use App\Models\Streak;
use App\Models\User;
use App\Models\UserBadge;
use App\Services\BadgeService;
use App\Services\BlockService;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Queue;
use Laravel\Sanctum\Sanctum;

it('evaluates every badge rule type using validated steps only, deduplicates awards, and creates badge posts only for major badges', function () {
    Queue::fake();

    $user = User::factory()->create(['timezone' => 'UTC', 'is_private' => false]);
    Sanctum::actingAs($user);

    // 1. total_steps + day_steps (validated steps via /steps/sync -> First 1,000 Steps + First 10k Day)
    $this->postJson('/api/v1/steps/sync', [
        'date' => now()->utc()->toDateString(),
        'total_steps' => 11000,
        'source' => 'health_connect',
    ])->assertOk();

    expect($user->fresh()->total_steps)->toBe(11000)
        ->and(UserBadge::where('user_id', $user->id)->count())->toBe(2)
        ->and(Post::where('user_id', $user->id)->where('type', Post::TYPE_BADGE)->count())->toBe(0); // non-major badges don't create badge posts

    // Manual steps (1,000,000) do NOT count toward total_steps or badges!
    DailyStep::create([
        'user_id' => $user->id,
        'date' => now()->utc()->subDay()->toDateString(),
        'steps' => 1000000,
        'is_validated' => true,
        'is_manual' => true,
        'validation_status' => 'clean',
    ]);
    $badgeService = app(BadgeService::class);
    $badgeService->syncUserTotalSteps($user);
    $badgeService->evaluate($user->fresh(), BadgeService::TRIGGER_STEPS);
    expect($user->fresh()->total_steps)->toBe(11000);

    // 2. streak (30-day streak IS a major badge -> creates type=badge post + notification!)
    Streak::updateOrCreate(['user_id' => $user->id], ['current' => 30, 'longest' => 30]);
    event(new StreakMilestoneReached($user, 30, now()->utc()->toDateString()));

    // Running evaluation twice does NOT create duplicate user_badges or duplicate posts
    $badgeService->evaluate($user, BadgeService::TRIGGER_STREAK);

    $streak30Id = Badge::where('key', 'streak_30')->value('id');
    expect(UserBadge::where('user_id', $user->id)->where('badge_id', $streak30Id)->count())->toBe(1)
        ->and(Post::where('user_id', $user->id)->where('type', Post::TYPE_BADGE)->count())->toBe(1)
        ->and(AppNotification::where('user_id', $user->id)->where('type', AppNotification::TYPE_BADGE_EARNED)->exists())->toBeTrue();

    // 3. challenge_wins
    $challenge = Challenge::create([
        'creator_id' => $user->id,
        'name' => 'Champ',
        'type' => Challenge::TYPE_DUEL,
        'duration_days' => 3,
        'start_date' => now()->subDays(4)->toDateString(),
        'end_date' => now()->subDay()->toDateString(),
        'status' => Challenge::STATUS_COMPLETED,
        'winner_id' => $user->id,
        'is_tie' => false,
    ]);
    event(new ChallengeWon($challenge, $user));
    expect(UserBadge::where('user_id', $user->id)->where('badge_id', Badge::where('key', 'challenge_winner')->value('id'))->exists())->toBeTrue();

    // 4. league_promotions
    $bronze = LeagueTier::bronze();
    $silver = LeagueTier::byKeyOrName('silver');
    $league = League::create(['tier_id' => $bronze->id, 'week_start' => now()->subWeek()->toDateString(), 'week_end' => now()->subDay()->toDateString(), 'status' => League::STATUS_CLOSED]);
    LeagueMember::create(['league_id' => $league->id, 'user_id' => $user->id, 'weekly_steps' => 50000, 'final_rank' => 1, 'result' => LeagueMember::RESULT_PROMOTED]);
    event(new LeaguePromoted($user, $league, $bronze, $silver));
    expect(UserBadge::where('user_id', $user->id)->where('badge_id', Badge::where('key', 'league_promotion')->value('id'))->exists())->toBeTrue();

    // 5. posts
    $this->postJson('/api/v1/posts', ['caption' => 'My first walk post!'])->assertCreated();
    expect(UserBadge::where('user_id', $user->id)->where('badge_id', Badge::where('key', 'first_post')->value('id'))->exists())->toBeTrue();

    // 6. followers (10 followers)
    $followers = User::factory()->count(10)->create();
    foreach ($followers as $f) {
        Follow::create(['follower_id' => $f->id, 'following_id' => $user->id, 'status' => Follow::STATUS_ACCEPTED]);
    }
    $user->update(['followers_count' => 10]);
    $badgeService->evaluate($user->fresh(), BadgeService::TRIGGER_FOLLOWER);
    expect(UserBadge::where('user_id', $user->id)->where('badge_id', Badge::where('key', 'followers_10')->value('id'))->exists())->toBeTrue();

    // Endpoints: GET /badges (with progress), GET /badges/unseen, POST /badges/{id}/seen
    $all = $this->getJson('/api/v1/badges')->assertOk();
    expect(count($all->json('data')))->toBe(12);
    $hundredK = collect($all->json('data'))->firstWhere('key', 'total_100k_steps');
    expect($hundredK['earned'])->toBeFalse()
        ->and($hundredK['progress']['current'])->toBe(11000)
        ->and($hundredK['progress']['threshold'])->toBe(100000)
        ->and($hundredK['progress']['percent'])->toBe(11);

    $unseenBefore = $this->getJson('/api/v1/badges/unseen')->assertOk()->json('data');
    expect(count($unseenBefore))->toBeGreaterThanOrEqual(7);

    $this->postJson("/api/v1/badges/{$streak30Id}/seen")
        ->assertOk()
        ->assertJsonPath('data.key', 'streak_30');

    $unseenAfter = $this->getJson('/api/v1/badges/unseen')->assertOk()->json('data');
    expect(count($unseenAfter))->toBe(count($unseenBefore) - 1);
});

it('serves public profiles, locked private profiles for non-followers, full profile for followers, and 404 for blocked users', function () {
    $viewer = User::factory()->create();
    $publicUser = User::factory()->create([
        'name' => 'Public Runner',
        'username' => 'public_runner',
        'bio' => 'Walking daily',
        'is_private' => false,
        'total_steps' => 45000,
        'followers_count' => 5,
        'following_count' => 3,
    ]);
    $privateUser = User::factory()->create([
        'name' => 'Private Runner',
        'username' => 'private_runner',
        'bio' => 'Secret bio',
        'is_private' => true,
        'total_steps' => 99000,
        'followers_count' => 2,
        'following_count' => 1,
    ]);
    $blockedUser = User::factory()->create(['is_private' => false]);

    Streak::create(['user_id' => $publicUser->id, 'current' => 12, 'longest' => 25]);
    Post::factory()->count(2)->create(['user_id' => $publicUser->id]);

    $badges = Badge::orderBy('sort_order')->take(8)->get();
    foreach ($badges as $b) {
        UserBadge::create(['user_id' => $publicUser->id, 'badge_id' => $b->id, 'earned_at' => now()]);
    }

    app(BlockService::class)->block($viewer, $blockedUser);

    Sanctum::actingAs($viewer);

    // Blocked user profile & badges -> 404
    $this->getJson("/api/v1/users/{$blockedUser->id}/profile")->assertStatus(404);
    $this->getJson("/api/v1/users/{$blockedUser->id}/badges")->assertStatus(404);

    // Public profile -> full payload with top 6 badges
    $this->getJson("/api/v1/users/{$publicUser->id}/profile")
        ->assertOk()
        ->assertJsonPath('data.username', 'public_runner')
        ->assertJsonPath('data.bio', 'Walking daily')
        ->assertJsonPath('data.streak.current', 12)
        ->assertJsonPath('data.streak.longest', 25)
        ->assertJsonPath('data.total_steps', 45000)
        ->assertJsonPath('data.post_count', 2)
        ->assertJsonPath('data.locked', false)
        ->assertJsonPath('data.follow_status', 'none')
        ->assertJsonCount(6, 'data.top_badges');

    $this->getJson("/api/v1/users/{$publicUser->id}/badges")
        ->assertOk()
        ->assertJsonCount(8, 'data');

    // Private profile viewed by non-follower -> locked=true, omits bio/streak/total_steps/top_badges
    $lockedResp = $this->getJson("/api/v1/users/{$privateUser->id}/profile")
        ->assertOk()
        ->assertJsonPath('data.username', 'private_runner')
        ->assertJsonPath('data.locked', true)
        ->assertJsonPath('data.is_private', true)
        ->assertJsonMissingPath('data.bio')
        ->assertJsonMissingPath('data.total_steps')
        ->assertJsonMissingPath('data.top_badges');

    $this->getJson("/api/v1/users/{$privateUser->id}/badges")->assertStatus(403);

    // Once accepted follower -> unlocked full profile
    Follow::create(['follower_id' => $viewer->id, 'following_id' => $privateUser->id, 'status' => Follow::STATUS_ACCEPTED]);
    $this->getJson("/api/v1/users/{$privateUser->id}/profile")
        ->assertOk()
        ->assertJsonPath('data.locked', false)
        ->assertJsonPath('data.is_following', true)
        ->assertJsonPath('data.follow_status', 'following')
        ->assertJsonPath('data.bio', 'Secret bio')
        ->assertJsonPath('data.total_steps', 99000);
});
