<?php

use App\Models\ChallengeParticipant;
use App\Models\LeagueMember;
use App\Models\Post;
use App\Models\User;
use App\Services\PostService;
use Illuminate\Support\Facades\Broadcast;

/*
|--------------------------------------------------------------------------
| Broadcast Channels (Laravel Reverb)
|--------------------------------------------------------------------------
*/

Broadcast::channel('users.{userId}', function (User $user, int $userId): bool {
    return $user->id === $userId;
});

Broadcast::channel('posts.{postId}', function (User $user, int $postId): bool {
    $post = Post::with('user')->find($postId);
    if ($post === null) {
        return false;
    }

    return app(PostService::class)->canViewPost($user, $post);
});

Broadcast::channel('leagues.{leagueId}', function (User $user, int $leagueId): bool {
    return LeagueMember::query()
        ->where('league_id', $leagueId)
        ->where('user_id', $user->id)
        ->exists();
});

Broadcast::channel('challenges.{challengeId}', function (User $user, int $challengeId): bool {
    return ChallengeParticipant::query()
        ->where('challenge_id', $challengeId)
        ->where('user_id', $user->id)
        ->whereIn('status', [
            ChallengeParticipant::STATUS_ACCEPTED,
            ChallengeParticipant::STATUS_INVITED,
        ])
        ->exists();
});
