<?php

namespace App\Services;

use App\Events\LeaguePromoted;
use App\Events\LeagueRankUpdated;
use App\Models\AppNotification;
use App\Models\DailyStep;
use App\Models\League;
use App\Models\LeagueMember;
use App\Models\LeagueTier;
use App\Models\User;
use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Redis;

/**
 * Duolingo-style weekly leagues service:
 *  - Weeks run Monday 00:00 UTC through Sunday 23:59:59 UTC
 *  - Auto-joins a user once they reach 1,000 validated steps in the week
 *  - Groups up to 30 users per tier, preferring groups of similar activity
 *  - Uses a Redis sorted set per league with automatic MySQL fallback
 *  - Shadow-excludes users with users.leaderboard_excluded = true from others' views
 *  - Breaks ties by earlier score_reached_at
 *  - Idempotent Sunday 23:59 UTC closing with promotion/demotion zones, tier updates,
 *    stored end-of-week results, and queued push notifications
 */
class LeagueService
{
    public const MIN_JOIN_STEPS = 1000;
    public const MAX_GROUP_SIZE = 30;
    public const BROADCAST_THROTTLE_SECONDS = 10;

    public function __construct(
        private readonly NotificationDispatcher $notifications,
    ) {}

    /**
     * Return [Monday 00:00:00 UTC, Sunday 23:59:59 UTC] for the week containing $at.
     *
     * @return array{0: CarbonImmutable, 1: CarbonImmutable}
     */
    public function currentWeek(?CarbonImmutable $at = null): array
    {
        $now = ($at ?? CarbonImmutable::now('UTC'))->utc();
        $start = $now->startOfWeek(CarbonImmutable::MONDAY);
        $end = $start->addDays(6)->endOfDay();

        return [$start, $end];
    }

    /**
     * Sum ONLY validated, non-manual steps for the user during the given week.
     */
    public function validatedWeeklySteps(
        User $user,
        ?CarbonImmutable $weekStart = null,
        ?CarbonImmutable $weekEnd = null,
    ): int {
        [$start, $end] = $weekStart && $weekEnd
            ? [$weekStart, $weekEnd]
            : $this->currentWeek();

        return (int) DailyStep::query()
            ->where('user_id', $user->id)
            ->whereBetween('date', [$start->toDateString(), $end->toDateString()])
            ->where('is_validated', true)
            ->where('is_manual', false)
            ->where(function ($q): void {
                $q->whereIn('validation_status', [DailyStep::VALIDATION_CLEAN, 'approved'])
                    ->orWhereNull('validation_status');
            })
            ->sum('steps');
    }

    /**
     * Invoked on StepsSynced: joins the user once they reach 1,000 validated
     * steps in the current week, updates weekly_steps & Redis ZSET, and emits
     * a throttled Reverb rank update.
     */
    public function syncUserFromSteps(User $user): ?LeagueMember
    {
        [$start, $end] = $this->currentWeek();
        $weeklySteps = $this->validatedWeeklySteps($user, $start, $end);

        $membership = $this->findActiveMembership($user, $start);

        if ($membership === null) {
            if ($weeklySteps < self::MIN_JOIN_STEPS) {
                return null;
            }

            $membership = $this->assignToLeague($user, $weeklySteps, $start, $end);
        } else {
            $changed = $membership->weekly_steps !== $weeklySteps;
            $updates = ['weekly_steps' => $weeklySteps];
            if ($changed) {
                $updates['score_reached_at'] = now()->utc();
            }
            $membership->update($updates);
        }

        $membership = $membership->fresh();
        $this->updateRedisScore($membership, $user);
        $this->maybeBroadcastRankUpdate($user, $membership);

        return $membership;
    }

    /**
     * Explicit membership assignment (assigns to an open group < 30 members in
     * user's current tier, preferring similar activity).
     */
    public function ensureMembership(User $user, ?int $activityHintSteps = null): LeagueMember
    {
        [$start, $end] = $this->currentWeek();
        $existing = $this->findActiveMembership($user, $start);
        if ($existing !== null) {
            return $existing;
        }

        $weeklySteps = $activityHintSteps ?? $this->validatedWeeklySteps($user, $start, $end);

        return $this->assignToLeague($user, $weeklySteps, $start, $end);
    }

    /**
     * Return the active league view for $viewer (including shadow exclusion:
     * excluded users see themselves but are hidden from everyone else).
     *
     * @return array<string, mixed>|null
     */
    public function getCurrentLeagueForUser(User $viewer): ?array
    {
        [$start, $end] = $this->currentWeek();
        $membership = $this->findActiveMembership($viewer, $start);
        if ($membership === null) {
            return null;
        }

        $league = $membership->league()->with('leagueTier')->firstOrFail();
        $tier = $league->leagueTier ?? LeagueTier::byKeyOrName($league->tier);

        $orderedMembers = $this->rankedMembersForViewer($league, $viewer);
        [$promoteSize, $demoteSize] = $this->zoneSizes($tier, $orderedMembers->count());

        $totalCount = $orderedMembers->count();
        $myRank = null;

        $membersPayload = $orderedMembers->values()->map(function (LeagueMember $m, int $index) use (
            $viewer,
            $promoteSize,
            $demoteSize,
            $totalCount,
            &$myRank,
        ): array {
            $rank = $index + 1;
            if ($m->user_id === $viewer->id) {
                $myRank = $rank;
            }

            $zone = 'safe';
            if ($promoteSize > 0 && $rank <= $promoteSize) {
                $zone = 'promotion';
            } elseif ($demoteSize > 0 && $rank > ($totalCount - $demoteSize)) {
                $zone = 'demotion';
            }

            $rankChange = $m->previous_rank !== null
                ? ($m->previous_rank - $rank)
                : 0;

            return [
                'rank' => $rank,
                'rank_change' => $rankChange,
                'weekly_steps' => (int) $m->weekly_steps,
                'zone' => $zone,
                'is_me' => $m->user_id === $viewer->id,
                'user' => [
                    'id' => $m->user->id,
                    'name' => $m->user->name,
                    'username' => $m->user->username,
                    'avatar_url' => $m->user->resolvedAvatarUrl(),
                    'streak' => [
                        'current' => (int) ($m->user->streak?->current ?? 0),
                        'longest' => (int) ($m->user->streak?->longest ?? 0),
                    ],
                ],
            ];
        })->all();

        $timeLeft = max(0, (int) CarbonImmutable::now('UTC')->diffInSeconds($end, false));

        return [
            'league_id' => $league->id,
            'tier' => [
                'id' => $tier->id,
                'key' => $tier->key,
                'name' => $tier->name,
                'rank_order' => $tier->rank_order,
            ],
            'week_start' => $league->week_start->toDateString(),
            'week_end' => $league->week_end->toDateString(),
            'time_left_seconds' => $timeLeft,
            'promotion_zone_size' => $promoteSize,
            'demotion_zone_size' => $demoteSize,
            'my_rank' => $myRank,
            'members' => $membersPayload,
        ];
    }

    /**
     * Snapshot each active league member's current rank once per hour so
     * `rank_change` vs the last hour is accurate.
     */
    public function snapshotHourlyRanks(): void
    {
        $nowUtc = now()->utc();

        League::query()
            ->where('status', League::STATUS_ACTIVE)
            ->chunkById(50, function (Collection $leagues) use ($nowUtc): void {
                foreach ($leagues as $league) {
                    $members = $this->orderedMembersQuery($league)
                        ->whereHas('user', fn ($q) => $q->where('leaderboard_excluded', false))
                        ->get();

                    foreach ($members->values() as $idx => $member) {
                        $member->forceFill([
                            'previous_rank' => $idx + 1,
                            'previous_rank_at' => $nowUtc,
                        ])->saveQuietly();
                    }
                }
            });
    }

    /**
     * Weekly closing job (Sunday 23:59 UTC): chunked, transactional, idempotent.
     * Ranks members (ties broken by earlier score_reached_at), assigns
     * promoted/stayed/demoted, updates users.current_tier_id, marks league
     * closed, and queues push + stored end-of-week results.
     */
    public function finalizeWeek(?CarbonImmutable $at = null): int
    {
        [$weekStart] = $this->currentWeek($at);
        $closedCount = 0;

        League::query()
            ->where('status', League::STATUS_ACTIVE)
            ->where('week_start', '<=', $weekStart->toDateString())
            ->orderBy('id')
            ->chunkById(50, function (Collection $leagues) use (&$closedCount): void {
                foreach ($leagues as $league) {
                    if ($this->closeLeague($league)) {
                        $closedCount++;
                    }
                }
            });

        return $closedCount;
    }

    /**
     * Close a single league idempotently inside a transaction.
     */
    public function closeLeague(League $league): bool
    {
        $notificationsToSend = [];
        $promotionsToDispatch = [];

        $closed = DB::transaction(function () use ($league, &$notificationsToSend, &$promotionsToDispatch): bool {
            $lockedLeague = League::query()
                ->with('leagueTier')
                ->where('id', $league->id)
                ->lockForUpdate()
                ->first();

            if ($lockedLeague === null || $lockedLeague->status === League::STATUS_CLOSED) {
                return false;
            }

            $tier = $lockedLeague->leagueTier ?? LeagueTier::byKeyOrName($lockedLeague->tier);

            $allMembers = $this->orderedMembersQuery($lockedLeague)
                ->with('user.notificationSetting')
                ->lockForUpdate()
                ->get();

            // Separate eligible members from shadow-excluded members so excluded users
            // never displace legitimate members from promotion spots.
            $eligible = $allMembers->filter(fn (LeagueMember $m): bool => ! ($m->user?->leaderboard_excluded ?? false))->values();
            $excluded = $allMembers->filter(fn (LeagueMember $m): bool => (bool) ($m->user?->leaderboard_excluded ?? false))->values();

            $activeEligible = $eligible->filter(fn (LeagueMember $m): bool => $m->weekly_steps > 0)->values();
            [$promoteSize, $demoteSize] = $this->zoneSizes($tier, $activeEligible->count());
            $activeCount = $activeEligible->count();

            $rank = 1;
            foreach ($eligible as $member) {
                $user = $member->user;
                $isInactive = $member->weekly_steps <= 0;

                if ($isInactive) {
                    // Inactive users (0 steps) are demoted (except Bronze stays Bronze) and not carried forward.
                    $result = $tier->isBottomTier()
                        ? LeagueMember::RESULT_STAYED
                        : LeagueMember::RESULT_DEMOTED;
                    $nextTier = $tier->previousTier();
                } elseif ($promoteSize > 0 && $rank <= $promoteSize) {
                    $result = LeagueMember::RESULT_PROMOTED;
                    $nextTier = $tier->nextTier();
                } elseif ($demoteSize > 0 && $rank > ($activeCount - $demoteSize)) {
                    $result = LeagueMember::RESULT_DEMOTED;
                    $nextTier = $tier->previousTier();
                } else {
                    $result = LeagueMember::RESULT_STAYED;
                    $nextTier = $tier;
                }

                $member->update([
                    'final_rank' => $rank,
                    'result' => $result,
                    'result_seen_at' => null,
                ]);

                if ($user !== null) {
                    $user->forceFill(['current_tier_id' => $nextTier->id])->saveQuietly();
                    $notificationsToSend[] = [
                        'user' => $user,
                        'league_member_id' => $member->id,
                        'rank' => $rank,
                        'result' => $result,
                        'from_tier' => $tier->name,
                        'to_tier' => $nextTier->name,
                    ];

                    if ($result === LeagueMember::RESULT_PROMOTED) {
                        $promotionsToDispatch[] = [
                            'user' => $user,
                            'league' => $lockedLeague,
                            'from_tier' => $tier,
                            'to_tier' => $nextTier,
                        ];
                    }
                }

                $rank++;
            }

            // Compute shadow rank & result for excluded members without affecting eligible users.
            foreach ($excluded as $member) {
                $shadowRank = $eligible->filter(fn (LeagueMember $other): bool =>
                    $other->weekly_steps > $member->weekly_steps
                    || ($other->weekly_steps === $member->weekly_steps && $this->reachedEarlier($other, $member))
                )->count() + 1;

                $result = $member->weekly_steps <= 0 && ! $tier->isBottomTier()
                    ? LeagueMember::RESULT_DEMOTED
                    : LeagueMember::RESULT_STAYED;

                $member->update([
                    'final_rank' => $shadowRank,
                    'result' => $result,
                    'result_seen_at' => null,
                ]);
            }

            $lockedLeague->update([
                'status' => League::STATUS_CLOSED,
                'finalized' => true,
            ]);

            return true;
        });

        if ($closed) {
            $this->clearRedisLeaderboard($league->id);

            foreach ($promotionsToDispatch as $promo) {
                event(new LeaguePromoted(
                    user: $promo['user'],
                    league: $promo['league'],
                    fromTier: $promo['from_tier'],
                    toTier: $promo['to_tier'],
                ));
            }

            foreach ($notificationsToSend as $item) {
                $body = match ($item['result']) {
                    LeagueMember::RESULT_PROMOTED => "You finished #{$item['rank']} in {$item['from_tier']} League and promoted to {$item['to_tier']}!",
                    LeagueMember::RESULT_DEMOTED => "You finished #{$item['rank']} in {$item['from_tier']} League and moved to {$item['to_tier']}.",
                    default => "You finished #{$item['rank']} and stayed in {$item['from_tier']} League.",
                };

                $this->notifications->send(
                    recipient: $item['user'],
                    type: AppNotification::TYPE_LEAGUE_RESULT,
                    title: 'Weekly league results are in!',
                    body: $body,
                    data: [
                        'league_member_id' => $item['league_member_id'],
                        'result' => $item['result'],
                        'final_rank' => $item['rank'],
                        'tier' => $item['to_tier'],
                    ],
                );
            }
        }

        return $closed;
    }

    /**
     * Compute non-overlapping [promotion_zone_size, demotion_zone_size] for any league size.
     *
     * @return array{0: int, 1: int}
     */
    public function zoneSizes(LeagueTier $tier, int $memberCount): array
    {
        if ($memberCount <= 0) {
            return [0, 0];
        }

        if ($memberCount === 1) {
            return [$tier->isTopTier() ? 0 : 1, 0];
        }

        $promote = $tier->isTopTier()
            ? 0
            : min($tier->promote_count, max(1, (int) floor($memberCount / 2)));

        $remaining = max(0, $memberCount - $promote);
        $demote = $tier->isBottomTier()
            ? 0
            : min($tier->demote_count, $remaining);

        return [$promote, $demote];
    }

    public function resolveUserTier(User $user): LeagueTier
    {
        if ($user->current_tier_id !== null) {
            $tier = $user->relationLoaded('currentTier')
                ? $user->currentTier
                : LeagueTier::find($user->current_tier_id);
            if ($tier !== null) {
                return $tier;
            }
        }

        $bronze = LeagueTier::bronze();
        $user->forceFill(['current_tier_id' => $bronze->id])->saveQuietly();

        return $bronze;
    }

    public function findActiveMembership(User $user, CarbonImmutable $weekStart): ?LeagueMember
    {
        return LeagueMember::query()
            ->where('user_id', $user->id)
            ->whereHas('league', fn ($q) => $q
                ->where('week_start', $weekStart->toDateString())
                ->where('status', League::STATUS_ACTIVE))
            ->first();
    }

    /**
     * Assign user to an open group (< 30 members) in their tier preferring the
     * group whose average activity is closest to the user's activity.
     */
    private function assignToLeague(
        User $user,
        int $weeklySteps,
        CarbonImmutable $start,
        CarbonImmutable $end,
    ): LeagueMember {
        $tier = $this->resolveUserTier($user);

        return DB::transaction(function () use ($user, $tier, $weeklySteps, $start, $end): LeagueMember {
            $existing = $this->findActiveMembership($user, $start);
            if ($existing !== null) {
                return $existing;
            }

            $openGroups = League::query()
                ->where('tier_id', $tier->id)
                ->where('week_start', $start->toDateString())
                ->where('status', League::STATUS_ACTIVE)
                ->withCount('members')
                ->withAvg('members', 'weekly_steps')
                ->get()
                ->filter(fn (League $g): bool => $g->members_count < self::MAX_GROUP_SIZE);

            // Pick the open group with average weekly steps closest to the user's current activity.
            $chosen = $openGroups
                ->sortBy(fn (League $g): float => abs(((float) ($g->members_avg_weekly_steps ?? 0)) - $weeklySteps))
                ->first();

            if ($chosen === null) {
                $nextGroupNumber = League::query()
                    ->where('tier_id', $tier->id)
                    ->where('week_start', $start->toDateString())
                    ->count() + 1;

                $chosen = League::create([
                    'tier_id' => $tier->id,
                    'tier' => $tier->name,
                    'week_start' => $start->toDateString(),
                    'week_end' => $end->toDateString(),
                    'status' => League::STATUS_ACTIVE,
                    'finalized' => false,
                    'group_number' => $nextGroupNumber,
                ]);
            }

            return LeagueMember::firstOrCreate(
                [
                    'league_id' => $chosen->id,
                    'user_id' => $user->id,
                ],
                [
                    'weekly_steps' => $weeklySteps,
                    'score_reached_at' => now()->utc(),
                ],
            );
        });
    }

    /**
     * Return ranked league members visible to $viewer (hides other shadow-excluded users).
     * Reads ranking order from the league's Redis sorted set first, falling back to
     * MySQL (and warming Redis) if the ZSET is cold or Redis is unavailable.
     *
     * @return Collection<int, LeagueMember>
     */
    private function rankedMembersForViewer(League $league, User $viewer): Collection
    {
        $redisOrderedUserIds = $this->readRedisRankingUserIds($league->id);

        if ($redisOrderedUserIds !== null && $redisOrderedUserIds !== []) {
            $eligibleCount = LeagueMember::query()
                ->where('league_id', $league->id)
                ->whereHas('user', fn ($q) => $q->where('leaderboard_excluded', false))
                ->count();
            if (count($redisOrderedUserIds) < $eligibleCount) {
                $redisOrderedUserIds = null;
            }
        }

        if ($redisOrderedUserIds !== null && $redisOrderedUserIds !== []) {
            $fetchIds = $viewer->leaderboard_excluded
                ? array_values(array_unique([...$redisOrderedUserIds, $viewer->id]))
                : $redisOrderedUserIds;

            $membersByUserId = LeagueMember::query()
                ->where('league_id', $league->id)
                ->whereIn('user_id', $fetchIds)
                ->with(['user.streak:id,user_id,current,longest'])
                ->get()
                ->keyBy('user_id');

            $ordered = collect($redisOrderedUserIds)
                ->map(fn (int $uid): ?LeagueMember => $membersByUserId->get($uid))
                ->filter(fn (?LeagueMember $m): bool => $m !== null && $m->user !== null && ! $m->user->leaderboard_excluded)
                ->values();

            // Shadow-excluded viewers still see themselves positioned accurately in their own league.
            if ($viewer->leaderboard_excluded) {
                $viewerMember = $membersByUserId->get($viewer->id);
                if ($viewerMember !== null) {
                    $ordered->push($viewerMember);
                    $ordered = $ordered->sort(function (LeagueMember $a, LeagueMember $b): int {
                        if ($a->weekly_steps !== $b->weekly_steps) {
                            return $b->weekly_steps <=> $a->weekly_steps;
                        }

                        return $this->reachedEarlier($a, $b) ? -1 : 1;
                    })->values();
                }
            }

            return $ordered;
        }

        // MySQL fallback + warm Redis sorted set for subsequent fast reads.
        $mysqlMembers = $this->orderedMembersQuery($league)
            ->with(['user.streak:id,user_id,current,longest'])
            ->whereHas('user', function ($q) use ($viewer): void {
                $q->where('leaderboard_excluded', false)
                    ->orWhere('users.id', $viewer->id);
            })
            ->get();

        $this->warmRedisLeaderboard($league->id, $mysqlMembers);

        return $mysqlMembers;
    }

    /**
     * Remove a newly shadow-excluded user from active league Redis ZSETs.
     */
    public function removeUserFromActiveRedisRanking(User $user): void
    {
        [$start] = $this->currentWeek();
        $membership = $this->findActiveMembership($user, $start);
        if ($membership === null) {
            return;
        }

        try {
            Redis::zrem($this->redisKey($membership->league_id), (string) $user->id);
        } catch (\Throwable) {
            // Ignore when Redis is unavailable.
        }
    }

    private function orderedMembersQuery(League $league)
    {
        return $league->members()
            ->orderByDesc('weekly_steps')
            ->orderByRaw('CASE WHEN score_reached_at IS NULL THEN 1 ELSE 0 END ASC')
            ->orderBy('score_reached_at')
            ->orderBy('id');
    }

    private function reachedEarlier(LeagueMember $a, LeagueMember $b): bool
    {
        if ($a->score_reached_at !== null && $b->score_reached_at !== null) {
            if (! $a->score_reached_at->equalTo($b->score_reached_at)) {
                return $a->score_reached_at->lt($b->score_reached_at);
            }
        }

        return $a->id < $b->id;
    }

    private function redisKey(int $leagueId): string
    {
        return "league:{$leagueId}:ranking";
    }

    private function updateRedisScore(LeagueMember $member, ?User $user = null): void
    {
        try {
            $excluded = $user !== null
                ? (bool) $user->leaderboard_excluded
                : (bool) User::where('id', $member->user_id)->value('leaderboard_excluded');

            if ($excluded) {
                Redis::zrem($this->redisKey($member->league_id), (string) $member->user_id);

                return;
            }

            $ts = $member->score_reached_at?->timestamp ?? now()->utc()->timestamp;
            // Higher steps win; earlier timestamp produces a slightly larger fractional bonus.
            $tieFraction = max(0.0, (9999999999 - $ts) / 10000000000);
            $score = $member->weekly_steps + $tieFraction;
            Redis::zadd($this->redisKey($member->league_id), $score, (string) $member->user_id);
        } catch (\Throwable) {
            // Gracefully fall back to MySQL ordering when Redis is unavailable.
        }
    }

    /**
     * @return list<int>|null
     */
    private function readRedisRankingUserIds(int $leagueId): ?array
    {
        try {
            $raw = Redis::zrevrange($this->redisKey($leagueId), 0, -1);
            if (! is_array($raw) || $raw === []) {
                return null;
            }

            return array_values(array_map('intval', $raw));
        } catch (\Throwable) {
            return null;
        }
    }

    /**
     * @param  Collection<int, LeagueMember>  $members
     */
    private function warmRedisLeaderboard(int $leagueId, Collection $members): void
    {
        try {
            $key = $this->redisKey($leagueId);
            foreach ($members as $member) {
                if ($member->user?->leaderboard_excluded) {
                    continue;
                }
                $ts = $member->score_reached_at?->timestamp ?? now()->utc()->timestamp;
                $tieFraction = max(0.0, (9999999999 - $ts) / 10000000000);
                Redis::zadd($key, $member->weekly_steps + $tieFraction, (string) $member->user_id);
            }
        } catch (\Throwable) {
            // Ignore when Redis is unavailable.
        }
    }

    private function clearRedisLeaderboard(int $leagueId): void
    {
        try {
            Redis::del($this->redisKey($leagueId));
        } catch (\Throwable) {
            // Ignore when Redis is unavailable.
        }
    }

    private function maybeBroadcastRankUpdate(User $user, LeagueMember $membership): void
    {
        // Shadow-excluded users never broadcast rank updates to other members.
        if ($user->leaderboard_excluded) {
            return;
        }

        $throttleKey = "league_broadcast_throttle:{$membership->league_id}";
        if (! Cache::add($throttleKey, true, self::BROADCAST_THROTTLE_SECONDS)) {
            return;
        }

        $rank = $this->computeRank($membership);
        event(new LeagueRankUpdated(
            leagueId: $membership->league_id,
            rank: $rank,
            weeklySteps: $membership->weekly_steps,
            userId: $user->id,
        ));
    }

    private function computeRank(LeagueMember $membership): int
    {
        try {
            $revRank = Redis::zrevrank($this->redisKey($membership->league_id), (string) $membership->user_id);
            if ($revRank !== null && $revRank !== false) {
                return ((int) $revRank) + 1;
            }
        } catch (\Throwable) {
            // Fall back to MySQL below.
        }

        $ahead = LeagueMember::query()
            ->where('league_id', $membership->league_id)
            ->whereHas('user', fn ($q) => $q->where('leaderboard_excluded', false))
            ->where(function ($q) use ($membership): void {
                $q->where('weekly_steps', '>', $membership->weekly_steps)
                    ->orWhere(function ($sub) use ($membership): void {
                        $sub->where('weekly_steps', $membership->weekly_steps)
                            ->where(function ($tie) use ($membership): void {
                                if ($membership->score_reached_at !== null) {
                                    $tie->where('score_reached_at', '<', $membership->score_reached_at)
                                        ->orWhere(function ($sameTime) use ($membership): void {
                                            $sameTime->where('score_reached_at', $membership->score_reached_at)
                                                ->where('id', '<', $membership->id);
                                        });
                                } else {
                                    $tie->whereNotNull('score_reached_at')
                                        ->orWhere('id', '<', $membership->id);
                                }
                            });
                    });
            })
            ->count();

        return $ahead + 1;
    }
}
