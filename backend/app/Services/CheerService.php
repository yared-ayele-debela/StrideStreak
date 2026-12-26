<?php

namespace App\Services;

use App\Events\CheerReceived;
use App\Models\AppNotification;
use App\Models\Cheer;
use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\Post;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Collection;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\ConflictHttpException;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

/**
 * Manages one-tap cheers, once-per-day-per-target deduplication, live Reverb
 * badge updates, batched cheer pushes, and "friends walking now" queries.
 */
class CheerService
{
    public function __construct(
        private readonly BlockService $blockService,
        private readonly NotificationService $notificationService,
    ) {}

    /**
     * Send a one-tap cheer to $recipient (optionally targeting a specific post).
     * Throws 409 Conflict if already sent today to the same target.
     */
    public function sendCheer(
        User $sender,
        User $recipient,
        string $type,
        ?int $postId = null,
    ): Cheer {
        if ($sender->id === $recipient->id) {
            throw ValidationException::withMessages([
                'user' => ['You cannot cheer yourself.'],
            ]);
        }

        if ($this->blockService->isBlockedBetween($sender, $recipient)) {
            throw new NotFoundHttpException('User not found.');
        }

        if ($postId !== null) {
            $post = Post::where('id', $postId)->where('user_id', $recipient->id)->first();
            if ($post === null) {
                throw ValidationException::withMessages([
                    'post_id' => ['The selected post does not belong to this user.'],
                ]);
            }
        }

        $todayUtc = CarbonImmutable::now('UTC')->toDateString();
        $targetKey = $postId !== null ? "post:{$postId}" : 'profile';

        $alreadySent = Cheer::query()
            ->where('from_user_id', $sender->id)
            ->where('to_user_id', $recipient->id)
            ->where('target_key', $targetKey)
            ->where('date', $todayUtc)
            ->exists();

        if ($alreadySent) {
            throw new ConflictHttpException('You already cheered this target today.');
        }

        $streakDays = (int) ($recipient->streak()->value('current') ?? 0);

        try {
            $cheer = Cheer::create([
                'from_user_id' => $sender->id,
                'to_user_id' => $recipient->id,
                'post_id' => $postId,
                'type' => $type,
                'streak_days' => $streakDays > 0 ? $streakDays : null,
                'date' => $todayUtc,
                'target_key' => $targetKey,
            ]);
        } catch (UniqueConstraintViolationException) {
            throw new ConflictHttpException('You already cheered this target today.');
        }

        $groupKey = "cheer:{$recipient->id}:{$targetKey}:{$todayUtc}";
        $targetText = $postId !== null
            ? 'your post'
            : ($streakDays > 0 ? "your {$streakDays}-day streak!" : 'your walk!');

        $this->notificationService->notify(
            user: $recipient,
            type: AppNotification::TYPE_CHEER,
            data: [
                'cheer_id' => $cheer->id,
                'cheer_type' => $type,
                'post_id' => $postId,
                'streak_days' => $cheer->streak_days,
                'from_user_id' => $sender->id,
            ],
            push: true,
            actor: $sender,
            title: 'New cheer!',
            body: "{$sender->name} cheered {$targetText}",
            groupKey: $groupKey,
        );

        $unreadCheers = Cheer::where('to_user_id', $recipient->id)->whereNull('read_at')->count();
        $unreadNotifs = AppNotification::where('user_id', $recipient->id)->whereNull('read_at')->count();

        event(new CheerReceived(
            recipientId: $recipient->id,
            cheerId: $cheer->id,
            fromUserId: $sender->id,
            fromUserName: $sender->name,
            cheerType: $type,
            postId: $postId,
            streakDays: $cheer->streak_days,
            unreadCheersCount: $unreadCheers,
            unreadNotificationsCount: $unreadNotifs,
        ));

        return $cheer->load('fromUser:id,name,username,avatar_url,avatar_path');
    }

    /**
     * Followed users who synced steps within the last 30 minutes (excluding blocked).
     *
     * @return Collection<int, array<string, mixed>>
     */
    public function friendsWalkingNow(User $viewer, int $limit = 15): Collection
    {
        $blockedIds = $this->blockService->blockedUserIdsFor($viewer);

        $followingIds = Follow::query()
            ->where('follower_id', $viewer->id)
            ->where('status', Follow::STATUS_ACCEPTED)
            ->pluck('following_id')
            ->all();

        $candidateIds = array_values(array_diff($followingIds, $blockedIds));
        if ($candidateIds === []) {
            return collect();
        }

        $cutoff = CarbonImmutable::now('UTC')->subMinutes(30);

        $recentSteps = DailyStep::query()
            ->whereIn('user_id', $candidateIds)
            ->whereNotNull('synced_at')
            ->where('synced_at', '>=', $cutoff)
            ->where('steps', '>', 0)
            ->with('user.streak:id,user_id,current,longest')
            ->orderByDesc('synced_at')
            ->get()
            ->unique('user_id')
            ->take($limit)
            ->values();

        return $recentSteps->map(fn (DailyStep $step): array => [
            'user_id' => $step->user_id,
            'name' => $step->user?->name,
            'username' => $step->user?->username,
            'avatar_url' => $step->user?->resolvedAvatarUrl(),
            'streak' => (int) ($step->user?->streak?->current ?? 0),
            'today_steps' => (int) $step->steps,
            'synced_at' => $step->synced_at?->utc()->toIso8601ZuluString(),
        ]);
    }
}
