<?php

use App\Http\Controllers\Api\V1\AccountController;
use App\Http\Controllers\Api\V1\Admin\StepFlagController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BadgeController;
use App\Http\Controllers\Api\V1\BlockController;
use App\Http\Controllers\Api\V1\ChallengeController;
use App\Http\Controllers\Api\V1\CheerController;
use App\Http\Controllers\Api\V1\CommentController;
use App\Http\Controllers\Api\V1\DeviceController;
use App\Http\Controllers\Api\V1\FeedController;
use App\Http\Controllers\Api\V1\FollowController;
use App\Http\Controllers\Api\V1\FriendsActivityController;
use App\Http\Controllers\Api\V1\HomeController;
use App\Http\Controllers\Api\V1\LeaderboardController;
use App\Http\Controllers\Api\V1\LeagueController;
use App\Http\Controllers\Api\V1\LegalController;
use App\Http\Controllers\Api\V1\MeController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\NotificationSettingController;
use App\Http\Controllers\Api\V1\PostController;
use App\Http\Controllers\Api\V1\PrivacyController;
use App\Http\Controllers\Api\V1\ProfileController;
use App\Http\Controllers\Api\V1\PublicProfileController;
use App\Http\Controllers\Api\V1\RecentSearchController;
use App\Http\Controllers\Api\V1\ReportController;
use App\Http\Controllers\Api\V1\StepsController;
use App\Http\Controllers\Api\V1\StreakController;
use App\Http\Controllers\Api\V1\UsernameController;
use App\Http\Controllers\Api\V1\UserSearchController;
use App\Http\Controllers\Api\V1\WalkController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    // Public auth endpoints — strictly throttled (5/min per IP + email)
    Route::middleware('throttle:auth')->group(function () {
        Route::post('auth/register', [AuthController::class, 'register']);
        Route::post('auth/login', [AuthController::class, 'login']);
        Route::post('auth/google', [AuthController::class, 'google']);
        Route::post('auth/forgot-password', [AuthController::class, 'forgotPassword']);
        Route::post('auth/reset-password', [AuthController::class, 'resetPassword']);
    });

    // Public utility endpoints — general API throttle (120/min)
    Route::middleware('throttle:api')->group(function () {
        Route::get('usernames/check', [UsernameController::class, 'check']);
        Route::get('legal/versions', [LegalController::class, 'versions']);
        Route::post('me/change-email/confirm', [AccountController::class, 'confirmEmailChange']);
    });

    // Authenticated API endpoints — Sanctum Bearer token + 120/min per user
    Route::middleware(['auth:sanctum', 'throttle:api', 'last_seen'])->group(function () {
        // Auth session management
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::post('auth/logout-all', [AuthController::class, 'logoutAll']);
        Route::post('auth/refresh', [AuthController::class, 'refresh']);
        Route::get('auth/me', [AuthController::class, 'me']);

        // Current user profile, avatar, account settings & GDPR
        Route::get('home', [HomeController::class, 'show']);
        Route::get('me', [MeController::class, 'show']);
        Route::patch('me', [MeController::class, 'update']);
        Route::delete('me', [AccountController::class, 'destroyAccount']);
        Route::post('me/change-password', [AccountController::class, 'changePassword']);
        Route::post('me/change-email', [AccountController::class, 'requestEmailChange']);
        Route::get('me/sessions', [AccountController::class, 'sessions']);
        Route::delete('me/sessions/{tokenId}', [AccountController::class, 'revokeSession']);
        Route::post('me/export', [AccountController::class, 'requestExport']);
        Route::post('me/consent', [AccountController::class, 'recordConsent']);
        Route::post('me/avatar', [MeController::class, 'uploadAvatar']);
        Route::post('me/onboarding/complete', [MeController::class, 'completeOnboarding']);
        Route::patch('me/privacy', [PrivacyController::class, 'update']);
        Route::get('me/notification-settings', [NotificationSettingController::class, 'show']);
        Route::patch('me/notification-settings', [NotificationSettingController::class, 'update']);
        Route::get('me/blocked', [BlockController::class, 'index']);
        Route::get('me/recent-searches', [RecentSearchController::class, 'index']);
        Route::post('me/recent-searches', [RecentSearchController::class, 'store']);
        Route::delete('me/recent-searches/{recentSearch}', [RecentSearchController::class, 'destroy']);
        Route::delete('me/recent-searches', [RecentSearchController::class, 'clear']);

        // Social graph: search, suggested, profiles, follows, blocks, reports
        Route::get('users/search', [UserSearchController::class, 'search']);
        Route::get('users/suggested', [UserSearchController::class, 'suggested']);
        Route::get('users/{user}', [UserSearchController::class, 'show']);
        Route::get('users/{user}/profile', [PublicProfileController::class, 'show']);
        Route::get('users/{user}/badges', [BadgeController::class, 'userBadges']);
        Route::post('users/{user}/follow', [FollowController::class, 'follow']);
        Route::delete('users/{user}/follow', [FollowController::class, 'unfollow']);
        Route::get('users/{user}/followers', [FollowController::class, 'followers']);
        Route::get('users/{user}/following', [FollowController::class, 'following']);
        Route::get('users/{user}/posts', [PostController::class, 'userPosts']);
        Route::post('users/{user}/block', [BlockController::class, 'block']);
        Route::delete('users/{user}/block', [BlockController::class, 'unblock']);
        Route::post('users/{user}/report', [ReportController::class, 'store']);
        Route::post('users/{user}/cheers', [CheerController::class, 'store'])->middleware('throttle:cheers');

        // Cheers, Notifications inbox, and Friends Walking Now
        Route::get('cheers/received', [CheerController::class, 'received']);
        Route::get('cheers/unread-count', [CheerController::class, 'unreadCount']);
        Route::post('cheers/mark-read', [CheerController::class, 'markRead']);

        Route::get('notifications', [NotificationController::class, 'index']);
        Route::get('notifications/unread-count', [NotificationController::class, 'unreadCount']);
        Route::post('notifications/read-all', [NotificationController::class, 'readAll']);
        Route::post('notifications/{notification}/read', [NotificationController::class, 'markRead']);
        Route::delete('notifications/{notification}', [NotificationController::class, 'destroy']);

        Route::get('friends/walking-now', [FriendsActivityController::class, 'walkingNow']);

        // Badges & Achievements
        Route::get('badges', [BadgeController::class, 'index']);
        Route::get('badges/unseen', [BadgeController::class, 'unseen']);
        Route::post('badges/{badge}/seen', [BadgeController::class, 'markSeen']);

        Route::get('follow-requests', [FollowController::class, 'incomingRequests']);
        Route::post('follow-requests/{followRequest}/accept', [FollowController::class, 'acceptRequest']);
        Route::post('follow-requests/{followRequest}/decline', [FollowController::class, 'declineRequest']);

        // Posts, Feed, Likes & Comments
        Route::get('feed', [FeedController::class, 'index']);
        Route::post('posts', [PostController::class, 'store'])->middleware('throttle:posts');
        Route::get('posts/{post}', [PostController::class, 'show']);
        Route::delete('posts/{post}', [PostController::class, 'destroy']);
        Route::post('posts/{post}/like', [PostController::class, 'like'])->middleware('throttle:likes');
        Route::delete('posts/{post}/like', [PostController::class, 'unlike'])->middleware('throttle:likes');
        Route::get('posts/{post}/comments', [CommentController::class, 'index']);
        Route::post('posts/{post}/comments', [CommentController::class, 'store'])->middleware('throttle:comments');
        Route::get('comments/{comment}/replies', [CommentController::class, 'replies']);
        Route::delete('comments/{comment}', [CommentController::class, 'destroy']);
        Route::post('comments/{comment}/like', [CommentController::class, 'like'])->middleware('throttle:likes');
        Route::delete('comments/{comment}/like', [CommentController::class, 'unlike'])->middleware('throttle:likes');

        // FCM device tokens
        Route::post('devices', [DeviceController::class, 'store']);
        Route::delete('devices/{token}', [DeviceController::class, 'destroy'])
            ->where('token', '.*');

        // Legacy profile aliases & existing feature endpoints
        Route::get('profile', [ProfileController::class, 'show']);
        Route::patch('profile', [ProfileController::class, 'update']);
        Route::post('profile/avatar', [ProfileController::class, 'avatar']);

        Route::post('steps/sync', [StepsController::class, 'sync']);
        Route::get('steps/today', [StepsController::class, 'today']);
        Route::get('steps/week', [StepsController::class, 'week']);
        Route::get('steps/month', [StepsController::class, 'month']);
        Route::get('steps/history', [StepsController::class, 'history']);
        Route::get('leaderboard', [LeaderboardController::class, 'index']);
        Route::get('leaderboard/friends', [LeaderboardController::class, 'friends']);
        Route::get('leaderboard/global', [LeaderboardController::class, 'global']);
        Route::get('streak', [StreakController::class, 'show']);

        Route::middleware('is_admin')->prefix('admin')->group(function () {
            Route::get('step-flags', [StepFlagController::class, 'index']);
            Route::post('step-flags/{flag}/approve', [StepFlagController::class, 'approve']);
            Route::post('step-flags/{flag}/reject', [StepFlagController::class, 'reject']);
            Route::post('users/{user}/exclusion', [StepFlagController::class, 'updateExclusion']);
        });

        Route::get('league/current', [LeagueController::class, 'current']);
        Route::get('league/history', [LeagueController::class, 'history']);
        Route::get('league/result/latest', [LeagueController::class, 'latestUnseenResult']);
        Route::post('league/result/{leagueMember}/seen', [LeagueController::class, 'markResultSeen']);

        Route::get('challenges', [ChallengeController::class, 'index']);
        Route::post('challenges', [ChallengeController::class, 'store']);
        Route::get('challenges/{challenge}', [ChallengeController::class, 'show']);
        Route::post('challenges/{challenge}/accept', [ChallengeController::class, 'accept']);
        Route::post('challenges/{challenge}/decline', [ChallengeController::class, 'decline']);
        Route::post('challenges/{challenge}/respond', [ChallengeController::class, 'respond']);
        Route::post('challenges/{challenge}/cancel', [ChallengeController::class, 'cancel']);
        Route::post('challenges/{challenge}/invite', [ChallengeController::class, 'invite']);
        Route::get('challenges/{challenge}/share', [ChallengeController::class, 'share']);

        // GPS Walks
        Route::get('walks', [WalkController::class, 'index']);
        Route::post('walks', [WalkController::class, 'store']);
        Route::get('walks/stats', [WalkController::class, 'stats']);
        Route::get('walks/{walk}', [WalkController::class, 'show']);
        Route::delete('walks/{walk}', [WalkController::class, 'destroy']);
        Route::post('walks/{walk}/post', [WalkController::class, 'post'])->middleware('throttle:posts');
    });
});
