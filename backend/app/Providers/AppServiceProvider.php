<?php

namespace App\Providers;

use App\Events\ChallengeWon;
use App\Events\LeaguePromoted;
use App\Events\PostCreated;
use App\Events\StepsSynced;
use App\Events\StreakMilestoneReached;
use App\Events\UserRegistered;
use App\Listeners\AwardChallengeWinnerBadge;
use App\Listeners\CreateMilestonePost;
use App\Listeners\EvaluateBadgesListener;
use App\Listeners\HandleStepsSyncedForStreak;
use App\Listeners\RecordInitialLastSeen;
use App\Listeners\UpdateChallengesOnStepsSynced;
use App\Listeners\UpdateLeagueOnStepsSynced;
use App\Models\Challenge;
use App\Models\Comment;
use App\Models\DeviceToken;
use App\Models\Follow;
use App\Models\Post;
use App\Models\StepFlag;
use App\Models\User;
use App\Models\Walk;
use App\Policies\ChallengePolicy;
use App\Policies\CommentPolicy;
use App\Policies\DeviceTokenPolicy;
use App\Policies\FollowPolicy;
use App\Policies\PostPolicy;
use App\Policies\StepFlagPolicy;
use App\Policies\UserPolicy;
use App\Policies\WalkPolicy;
use App\Services\BlocklistContentModerationService;
use App\Services\ContentModerationService;
use App\Services\GoogleIdTokenVerifier;
use App\Services\GoogleTokenInfoVerifier;
use App\Support\ApiResponse;
use Dedoc\Scramble\Scramble;
use Dedoc\Scramble\Support\Generator\OpenApi;
use Dedoc\Scramble\Support\Generator\SecurityScheme;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Events\QueryExecuted;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(GoogleIdTokenVerifier::class, GoogleTokenInfoVerifier::class);
        $this->app->bind(ContentModerationService::class, BlocklistContentModerationService::class);
    }

    public function boot(): void
    {
        Gate::policy(User::class, UserPolicy::class);
        Gate::policy(DeviceToken::class, DeviceTokenPolicy::class);
        Gate::policy(StepFlag::class, StepFlagPolicy::class);
        Gate::policy(Follow::class, FollowPolicy::class);
        Gate::policy(Post::class, PostPolicy::class);
        Gate::policy(Comment::class, CommentPolicy::class);
        Gate::policy(Challenge::class, ChallengePolicy::class);
        Gate::policy(Walk::class, WalkPolicy::class);

        Event::listen(UserRegistered::class, RecordInitialLastSeen::class);
        Event::listen(StepsSynced::class, HandleStepsSyncedForStreak::class);
        Event::listen(StepsSynced::class, UpdateLeagueOnStepsSynced::class);
        Event::listen(StepsSynced::class, UpdateChallengesOnStepsSynced::class);
        Event::listen(StepsSynced::class, [EvaluateBadgesListener::class, 'handleStepsSynced']);
        Event::listen(StreakMilestoneReached::class, CreateMilestonePost::class);
        Event::listen(StreakMilestoneReached::class, [EvaluateBadgesListener::class, 'handleStreakMilestone']);
        Event::listen(ChallengeWon::class, AwardChallengeWinnerBadge::class);
        Event::listen(ChallengeWon::class, [EvaluateBadgesListener::class, 'handleChallengeWon']);
        Event::listen(LeaguePromoted::class, [EvaluateBadgesListener::class, 'handleLeaguePromoted']);
        Event::listen(PostCreated::class, [EvaluateBadgesListener::class, 'handlePostCreated']);

        $this->configureRateLimiting();
        $this->configureOpenApiDocs();
        $this->configureObservability();
    }

    private function configureObservability(): void
    {
        // Catch N+1 lazy loading automatically in all non-production environments.
        Model::preventLazyLoading(! $this->app->isProduction());

        $slowQueryThresholdMs = (float) env('STRIDE_SLOW_QUERY_MS', 200);
        DB::listen(function (QueryExecuted $query) use ($slowQueryThresholdMs): void {
            if ($query->time >= $slowQueryThresholdMs) {
                Log::channel('slow_queries')->warning('Slow SQL query detected.', [
                    'time_ms' => round($query->time, 2),
                    'connection' => $query->connectionName,
                    'sql' => $query->sql,
                ]);
            }
        });
    }

    private function configureRateLimiting(): void
    {
        // Auth endpoints: 5 requests / minute per IP + normalized email
        RateLimiter::for('auth', function (Request $request) {
            $email = mb_strtolower(trim((string) $request->input('email', '')));
            $key = 'auth:'.$request->ip().'|'.$email;

            return Limit::perMinute(5)
                ->by($key)
                ->response(function (Request $req, array $headers) {
                    return ApiResponse::error(
                        message: 'Too many authentication attempts. Please try again shortly.',
                        code: 'RATE_LIMITED',
                        status: 429,
                        headers: $headers,
                    );
                });
        });

        // General API endpoints: 120 requests / minute per authenticated user (or IP if guest)
        RateLimiter::for('api', function (Request $request) {
            $key = $request->user()
                ? 'api:user:'.$request->user()->id
                : 'api:ip:'.$request->ip();

            return Limit::perMinute(120)
                ->by($key)
                ->response(function (Request $req, array $headers) {
                    return ApiResponse::error(
                        message: 'Too many requests. Please slow down.',
                        code: 'RATE_LIMITED',
                        status: 429,
                        headers: $headers,
                    );
                });
        });

        // Content creation & engagement limits: 10 posts/hr, 60 comments/hr, 300 likes/hr
        RateLimiter::for('posts', function (Request $request) {
            $key = 'posts:'.($request->user()?->id ?? $request->ip());

            return Limit::perHour(10)->by($key)->response(function (Request $req, array $headers) {
                return ApiResponse::error(
                    message: 'Hourly post limit reached (10 posts/hour).',
                    code: 'RATE_LIMITED',
                    status: 429,
                    headers: $headers,
                );
            });
        });

        RateLimiter::for('comments', function (Request $request) {
            $key = 'comments:'.($request->user()?->id ?? $request->ip());

            return Limit::perHour(60)->by($key)->response(function (Request $req, array $headers) {
                return ApiResponse::error(
                    message: 'Hourly comment limit reached (60 comments/hour).',
                    code: 'RATE_LIMITED',
                    status: 429,
                    headers: $headers,
                );
            });
        });

        RateLimiter::for('likes', function (Request $request) {
            $key = 'likes:'.($request->user()?->id ?? $request->ip());

            return Limit::perHour(300)->by($key)->response(function (Request $req, array $headers) {
                return ApiResponse::error(
                    message: 'Hourly like limit reached (300 likes/hour).',
                    code: 'RATE_LIMITED',
                    status: 429,
                    headers: $headers,
                );
            });
        });

        RateLimiter::for('cheers', function (Request $request) {
            $key = 'cheers:'.($request->user()?->id ?? $request->ip());

            return Limit::perHour(120)->by($key)->response(function (Request $req, array $headers) {
                return ApiResponse::error(
                    message: 'Hourly cheer limit reached (120 cheers/hour).',
                    code: 'RATE_LIMITED',
                    status: 429,
                    headers: $headers,
                );
            });
        });
    }

    private function configureOpenApiDocs(): void
    {
        if (class_exists(Scramble::class)) {
            Scramble::configure()
                ->withDocumentTransformers(function (OpenApi $openApi): void {
                    $openApi->secure(
                        SecurityScheme::http('bearer', 'Sanctum'),
                    );
                });
        }
    }
}
