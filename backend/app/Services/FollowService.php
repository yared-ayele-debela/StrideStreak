<?php

namespace App\Services;

use App\Models\AppNotification;
use App\Models\Follow;
use App\Models\Streak;
use App\Models\User;
use Illuminate\Contracts\Pagination\CursorPaginator;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

/**
 * Manages public/private follow flows, pending requests, privacy transitions,
 * prefix search, suggested users, and connection lists with transactional
 * counter consistency and zero N+1 queries.
 */
class FollowService
{
    public function __construct(
        private readonly BlockService $blockService,
        private readonly NotificationDispatcher $notifications,
    ) {}

    /**
     * Follow a user: instant `accepted` for public accounts, `pending` for private accounts.
     */
    public function follow(User $actor, User $target): Follow
    {
        if ($actor->id === $target->id) {
            throw ValidationException::withMessages([
                'user' => ['You cannot follow yourself.'],
            ]);
        }

        if ($this->blockService->isBlockedBetween($actor, $target)) {
            throw new NotFoundHttpException('User not found.');
        }

        $created = false;

        /** @var Follow $follow */
        $follow = DB::transaction(function () use ($actor, $target, &$created): Follow {
            $existing = Follow::query()
                ->where('follower_id', $actor->id)
                ->where('following_id', $target->id)
                ->lockForUpdate()
                ->first();

            if ($existing !== null) {
                return $existing;
            }

            $freshTarget = User::query()->where('id', $target->id)->lockForUpdate()->firstOrFail();
            $status = $freshTarget->is_private
                ? Follow::STATUS_PENDING
                : Follow::STATUS_ACCEPTED;

            $follow = Follow::create([
                'follower_id' => $actor->id,
                'following_id' => $target->id,
                'status' => $status,
            ]);

            if ($status === Follow::STATUS_ACCEPTED) {
                User::where('id', $actor->id)->increment('following_count');
                User::where('id', $target->id)->increment('followers_count');
            }

            $created = true;

            return $follow;
        });

        if ($created) {
            if ($follow->status === Follow::STATUS_ACCEPTED) {
                $this->notifications->send(
                    recipient: $target,
                    type: AppNotification::TYPE_NEW_FOLLOWER,
                    title: 'New follower',
                    body: "{$actor->name} started following you.",
                    actor: $actor,
                    data: ['follower_id' => $actor->id],
                );
                app(BadgeService::class)->evaluate($target->fresh() ?? $target, BadgeService::TRIGGER_FOLLOWER);
            } else {
                $this->notifications->send(
                    recipient: $target,
                    type: AppNotification::TYPE_FOLLOW_REQUEST,
                    title: 'Follow request',
                    body: "{$actor->name} requested to follow you.",
                    actor: $actor,
                    data: ['follow_request_id' => $follow->id, 'follower_id' => $actor->id],
                );
            }
        }

        return $follow;
    }

    /**
     * Unfollow an accepted target or cancel a pending follow request.
     */
    public function unfollow(User $actor, User $target): void
    {
        DB::transaction(function () use ($actor, $target): void {
            $follow = Follow::query()
                ->where('follower_id', $actor->id)
                ->where('following_id', $target->id)
                ->lockForUpdate()
                ->first();

            if ($follow === null) {
                return;
            }

            $wasAccepted = $follow->status === Follow::STATUS_ACCEPTED;
            $follow->delete();

            if ($wasAccepted) {
                User::where('id', $actor->id)
                    ->where('following_count', '>', 0)
                    ->decrement('following_count');
                User::where('id', $target->id)
                    ->where('followers_count', '>', 0)
                    ->decrement('followers_count');
            }
        });
    }

    /**
     * Accept a pending incoming follow request and increment counters atomically.
     */
    public function acceptRequest(User $owner, Follow $followRequest): Follow
    {
        $transitioned = false;

        /** @var Follow $accepted */
        $accepted = DB::transaction(function () use ($owner, $followRequest, &$transitioned): Follow {
            $locked = Follow::query()
                ->where('id', $followRequest->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ($locked->status === Follow::STATUS_ACCEPTED) {
                return $locked;
            }

            $locked->update(['status' => Follow::STATUS_ACCEPTED]);
            User::where('id', $locked->follower_id)->increment('following_count');
            User::where('id', $owner->id)->increment('followers_count');
            $transitioned = true;

            return $locked->fresh('follower');
        });

        if ($transitioned) {
            $requester = $accepted->follower;
            if ($requester !== null) {
                $this->notifications->send(
                    recipient: $requester,
                    type: AppNotification::TYPE_FOLLOW_REQUEST_ACCEPTED,
                    title: 'Follow request accepted',
                    body: "{$owner->name} accepted your follow request.",
                    actor: $owner,
                    data: ['user_id' => $owner->id],
                );
            }
            app(BadgeService::class)->evaluate($owner->fresh() ?? $owner, BadgeService::TRIGGER_FOLLOWER);
        }

        return $accepted;
    }

    public function declineRequest(Follow $followRequest): void
    {
        $followRequest->delete();
    }

    /**
     * Update account privacy. Switching private -> public auto-accepts all
     * pending incoming requests atomically and notifies those followers.
     *
     * @return array{user: User, auto_accepted_count: int}
     */
    public function updatePrivacy(User $user, bool $isPrivate): array
    {
        $acceptedFollowers = collect();

        DB::transaction(function () use ($user, $isPrivate, &$acceptedFollowers): void {
            $lockedUser = User::query()->where('id', $user->id)->lockForUpdate()->firstOrFail();
            $wasPrivate = (bool) $lockedUser->is_private;

            $lockedUser->update(['is_private' => $isPrivate]);

            if ($wasPrivate && ! $isPrivate) {
                $pending = Follow::query()
                    ->where('following_id', $lockedUser->id)
                    ->where('status', Follow::STATUS_PENDING)
                    ->with('follower')
                    ->lockForUpdate()
                    ->get();

                if ($pending->isNotEmpty()) {
                    $followIds = $pending->pluck('id')->all();
                    $followerIds = $pending->pluck('follower_id')->all();

                    Follow::query()
                        ->whereIn('id', $followIds)
                        ->update(['status' => Follow::STATUS_ACCEPTED]);

                    User::where('id', $lockedUser->id)
                        ->increment('followers_count', count($followerIds));
                    User::whereIn('id', $followerIds)
                        ->increment('following_count');

                    $acceptedFollowers = $pending->pluck('follower')->filter();
                }
            }
        });

        $freshUser = $user->fresh();

        foreach ($acceptedFollowers as $follower) {
            $this->notifications->send(
                recipient: $follower,
                type: AppNotification::TYPE_FOLLOW_REQUEST_ACCEPTED,
                title: 'Follow request accepted',
                body: "{$freshUser->name} accepted your follow request.",
                actor: $freshUser,
                data: ['user_id' => $freshUser->id],
            );
        }

        return [
            'user' => $freshUser,
            'auto_accepted_count' => $acceptedFollowers->count(),
        ];
    }

    /**
     * Cursor-paginated username/name prefix search excluding self & blocked users.
     * Uses a UNION across the indexed `username` and `name` columns so MySQL
     * performs two index range scans instead of a full table scan on OR.
     */
    public function searchUsers(User $viewer, string $query, int $perPage = 20): CursorPaginator
    {
        $prefix = mb_strtolower(trim($query));
        $excludedIds = [...$this->blockService->blockedUserIdsFor($viewer), $viewer->id];

        $byUsername = DB::table('users')
            ->select('id')
            ->whereNull('deleted_at')
            ->whereNotIn('id', $excludedIds)
            ->where('username', 'like', "{$prefix}%");

        $byName = DB::table('users')
            ->select('id')
            ->whereNull('deleted_at')
            ->whereNotIn('id', $excludedIds)
            ->where('name', 'like', "{$prefix}%");

        $matchingIds = $byUsername->union($byName);

        $paginator = User::query()
            ->whereIn('id', $matchingIds)
            ->with('streak:id,user_id,current,longest')
            ->orderBy('id')
            ->cursorPaginate($perPage);

        $this->hydrateFollowStatuses($viewer, collect($paginator->items()));

        return $paginator;
    }

    /**
     * Cursor-paginated followers list for $target with follow_status for $viewer.
     */
    public function getFollowers(User $viewer, User $target, int $perPage = 20): CursorPaginator
    {
        $blockedIds = $this->blockService->blockedUserIdsFor($viewer);

        $paginator = User::query()
            ->select('users.*')
            ->join('follows', 'follows.follower_id', '=', 'users.id')
            ->where('follows.following_id', $target->id)
            ->where('follows.status', Follow::STATUS_ACCEPTED)
            ->when($blockedIds !== [], fn ($q) => $q->whereNotIn('users.id', $blockedIds))
            ->with('streak:id,user_id,current,longest')
            ->orderBy('users.id')
            ->cursorPaginate($perPage);

        $this->hydrateFollowStatuses($viewer, collect($paginator->items()));

        return $paginator;
    }

    /**
     * Cursor-paginated following list for $target with follow_status for $viewer.
     */
    public function getFollowing(User $viewer, User $target, int $perPage = 20): CursorPaginator
    {
        $blockedIds = $this->blockService->blockedUserIdsFor($viewer);

        $paginator = User::query()
            ->select('users.*')
            ->join('follows', 'follows.following_id', '=', 'users.id')
            ->where('follows.follower_id', $target->id)
            ->where('follows.status', Follow::STATUS_ACCEPTED)
            ->when($blockedIds !== [], fn ($q) => $q->whereNotIn('users.id', $blockedIds))
            ->with('streak:id,user_id,current,longest')
            ->orderBy('users.id')
            ->cursorPaginate($perPage);

        $this->hydrateFollowStatuses($viewer, collect($paginator->items()));

        return $paginator;
    }

    /**
     * Up to 20 suggested walkers combining friends-of-friends and similar-streak users.
     *
     * @return Collection<int, User>
     */
    public function suggestedUsers(User $viewer, int $limit = 20): Collection
    {
        $limit = min(20, max(1, $limit));
        $blockedIds = $this->blockService->blockedUserIdsFor($viewer);

        // Users viewer already follows or has a pending request to
        $existingFollows = Follow::query()
            ->where('follower_id', $viewer->id)
            ->get(['following_id', 'status']);

        $acceptedFollowingIds = $existingFollows
            ->where('status', Follow::STATUS_ACCEPTED)
            ->pluck('following_id')
            ->all();

        $excludeIds = array_values(array_unique([
            $viewer->id,
            ...$blockedIds,
            ...$existingFollows->pluck('following_id')->all(),
        ]));

        // 1. Friends of friends ranked by mutual count
        $fofIds = [];
        if ($acceptedFollowingIds !== []) {
            $fofIds = Follow::query()
                ->select('following_id', DB::raw('COUNT(*) as mutuals'))
                ->whereIn('follower_id', $acceptedFollowingIds)
                ->where('status', Follow::STATUS_ACCEPTED)
                ->whereNotIn('following_id', $excludeIds)
                ->groupBy('following_id')
                ->orderByDesc('mutuals')
                ->limit($limit)
                ->pluck('following_id')
                ->all();
        }

        // 2. Users with similar active streaks
        $remaining = $limit - count($fofIds);
        $similarIds = [];
        if ($remaining > 0) {
            $myStreak = (int) (Streak::where('user_id', $viewer->id)->value('current') ?? 0);
            $similarExclude = array_values(array_unique([...$excludeIds, ...$fofIds]));

            $similarIds = Streak::query()
                ->whereNotIn('user_id', $similarExclude)
                ->whereBetween('current', [max(0, $myStreak - 5), $myStreak + 5])
                ->orderByRaw('ABS(current - ?) ASC', [$myStreak])
                ->limit($remaining)
                ->pluck('user_id')
                ->all();
        }

        // 3. Fill any remaining slots with active public users
        $orderedIds = array_values(array_unique([...$fofIds, ...$similarIds]));
        if (count($orderedIds) < $limit) {
            $fallbackExclude = array_values(array_unique([...$excludeIds, ...$orderedIds]));
            $extraIds = User::query()
                ->whereNotIn('id', $fallbackExclude)
                ->where('is_private', false)
                ->orderByDesc('followers_count')
                ->limit($limit - count($orderedIds))
                ->pluck('id')
                ->all();
            $orderedIds = array_values(array_unique([...$orderedIds, ...$extraIds]));
        }

        if ($orderedIds === []) {
            return collect();
        }

        $users = User::query()
            ->whereIn('id', $orderedIds)
            ->with('streak:id,user_id,current,longest')
            ->get()
            ->keyBy('id');

        $ordered = collect($orderedIds)
            ->map(fn (int $id): ?User => $users->get($id))
            ->filter()
            ->values();

        foreach ($ordered as $u) {
            $u->setAttribute('viewer_follow_status', 'none');
        }

        return $ordered;
    }

    /**
     * Batch-hydrates `viewer_follow_status` ('none' | 'pending' | 'following')
     * onto a collection of User models in 1 query (prevents N+1 queries).
     *
     * @param  Collection<int, User>  $users
     */
    public function hydrateFollowStatuses(User $viewer, Collection $users): void
    {
        if ($users->isEmpty()) {
            return;
        }

        $targetIds = $users->pluck('id')->all();
        $statusMap = Follow::query()
            ->where('follower_id', $viewer->id)
            ->whereIn('following_id', $targetIds)
            ->pluck('status', 'following_id');

        foreach ($users as $target) {
            if ($target->id === $viewer->id) {
                $target->setAttribute('viewer_follow_status', 'self');
                continue;
            }
            $raw = $statusMap->get($target->id);
            $target->setAttribute('viewer_follow_status', match ($raw) {
                Follow::STATUS_ACCEPTED => 'following',
                Follow::STATUS_PENDING => 'pending',
                default => 'none',
            });
        }
    }
}
