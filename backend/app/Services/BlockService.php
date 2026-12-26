<?php

namespace App\Services;

use App\Models\Block;
use App\Models\Follow;
use App\Models\RecentSearch;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Manages user blocking with bidirectional visibility hiding and atomic
 * follow-counter cleanup.
 */
class BlockService
{
    public function isBlockedBetween(User $a, User $b): bool
    {
        if ($a->id === $b->id) {
            return false;
        }

        return Block::query()
            ->where(function ($q) use ($a, $b): void {
                $q->where('blocker_id', $a->id)->where('blocked_id', $b->id);
            })
            ->orWhere(function ($q) use ($a, $b): void {
                $q->where('blocker_id', $b->id)->where('blocked_id', $a->id);
            })
            ->exists();
    }

    /**
     * Return every user ID that has blocked $user or been blocked by $user.
     *
     * @return list<int>
     */
    public function blockedUserIdsFor(User $user): array
    {
        $rows = Block::query()
            ->where('blocker_id', $user->id)
            ->orWhere('blocked_id', $user->id)
            ->get(['blocker_id', 'blocked_id']);

        $ids = [];
        foreach ($rows as $row) {
            $other = $row->blocker_id === $user->id ? $row->blocked_id : $row->blocker_id;
            $ids[(int) $other] = true;
        }

        return array_keys($ids);
    }

    /**
     * Block $target, remove any follow relationships in both directions,
     * keep denormalized counters accurate, and clear mutual recent searches.
     */
    public function block(User $blocker, User $target): Block
    {
        if ($blocker->id === $target->id) {
            throw ValidationException::withMessages([
                'user' => ['You cannot block yourself.'],
            ]);
        }

        return DB::transaction(function () use ($blocker, $target): Block {
            $block = Block::firstOrCreate([
                'blocker_id' => $blocker->id,
                'blocked_id' => $target->id,
            ]);

            // Remove follows in BOTH directions and decrement counters for accepted follows.
            $follows = Follow::query()
                ->where(function ($q) use ($blocker, $target): void {
                    $q->where('follower_id', $blocker->id)->where('following_id', $target->id);
                })
                ->orWhere(function ($q) use ($blocker, $target): void {
                    $q->where('follower_id', $target->id)->where('following_id', $blocker->id);
                })
                ->lockForUpdate()
                ->get();

            foreach ($follows as $follow) {
                $wasAccepted = $follow->status === Follow::STATUS_ACCEPTED;
                $followerId = $follow->follower_id;
                $followingId = $follow->following_id;

                $follow->delete();

                if ($wasAccepted) {
                    User::where('id', $followerId)
                        ->where('following_count', '>', 0)
                        ->decrement('following_count');
                    User::where('id', $followingId)
                        ->where('followers_count', '>', 0)
                        ->decrement('followers_count');
                }
            }

            // Hide each other from recent searches immediately.
            RecentSearch::query()
                ->where(function ($q) use ($blocker, $target): void {
                    $q->where('user_id', $blocker->id)->where('searched_user_id', $target->id);
                })
                ->orWhere(function ($q) use ($blocker, $target): void {
                    $q->where('user_id', $target->id)->where('searched_user_id', $blocker->id);
                })
                ->delete();

            return $block;
        });
    }

    public function unblock(User $blocker, User $target): void
    {
        Block::query()
            ->where('blocker_id', $blocker->id)
            ->where('blocked_id', $target->id)
            ->delete();
    }
}
