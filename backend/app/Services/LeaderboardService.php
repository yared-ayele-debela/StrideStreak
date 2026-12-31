<?php

namespace App\Services;

use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\User;
use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

/**
 * Powers Friends and Global leaderboards using ONLY validated, non-manual steps,
 * respecting blocks and shadow leaderboard exclusion.
 */
class LeaderboardService
{
    public const GLOBAL_CACHE_TTL_SECONDS = 60;
    public const GLOBAL_LIMIT = 100;

    public function __construct(
        private readonly BlockService $blockService,
        private readonly LeagueService $leagueService,
    ) {}

    /**
     * Invalidate cached global leaderboards when validated competition steps sync,
     * with an optional short cooldown in production to prevent cache stampedes.
     */
    public function invalidateGlobalCache(User $user): void
    {
        [$weekStart, $weekEnd] = $this->leagueService->currentWeek();
        $weekKey = "leaderboard:global:week:{$weekStart->toDateString()}:{$weekEnd->toDateString()}";
        $today = UserLocalDate::forUser($user);
        $todayKey = "leaderboard:global:today:{$today}:{$today}";

        $cooldownSeconds = (int) env('STRIDE_LEADERBOARD_INVALIDATE_COOLDOWN_S', app()->isProduction() ? 5 : 0);
        if ($cooldownSeconds > 0 && ! Cache::add('leaderboard:global:invalidate_lock', true, $cooldownSeconds)) {
            return;
        }

        Cache::forget($weekKey);
        Cache::forget($todayKey);
    }

    /**
     * Ranked list of people $viewer follows plus $viewer themselves.
     *
     * @return array<string, mixed>
     */
    public function friendsLeaderboard(User $viewer, string $period = 'week'): array
    {
        [$startDate, $endDate] = $this->dateRangeForPeriod($viewer, $period);
        $blockedIds = $this->blockService->blockedUserIdsFor($viewer);

        $followingIds = Follow::query()
            ->where('follower_id', $viewer->id)
            ->where('status', Follow::STATUS_ACCEPTED)
            ->pluck('following_id')
            ->all();

        $candidateIds = array_values(array_diff(
            array_unique([$viewer->id, ...$followingIds]),
            $blockedIds,
        ));

        $users = User::query()
            ->whereIn('id', $candidateIds)
            ->where(function ($q) use ($viewer): void {
                $q->where('leaderboard_excluded', false)
                    ->orWhere('id', $viewer->id);
            })
            ->with('streak:id,user_id,current,longest')
            ->get();

        $stepTotals = $this->validatedTotalsByUser($users->pluck('id')->all(), $startDate, $endDate);

        $ranked = $users
            ->map(fn (User $u): array => [
                'user' => $u,
                'steps' => $stepTotals[$u->id] ?? 0,
            ])
            ->sort(function (array $a, array $b): int {
                if ($a['steps'] !== $b['steps']) {
                    return $b['steps'] <=> $a['steps'];
                }

                return $a['user']->id <=> $b['user']->id;
            })
            ->values();

        $myRank = null;
        $entries = $ranked->map(function (array $row, int $idx) use ($viewer, &$myRank): array {
            $rank = $idx + 1;
            /** @var User $u */
            $u = $row['user'];
            if ($u->id === $viewer->id) {
                $myRank = $rank;
            }

            return [
                'rank' => $rank,
                'steps' => $row['steps'],
                'is_me' => $u->id === $viewer->id,
                'user' => [
                    'id' => $u->id,
                    'name' => $u->name,
                    'username' => $u->username,
                    'avatar_url' => $u->resolvedAvatarUrl(),
                    'streak' => [
                        'current' => (int) ($u->streak?->current ?? 0),
                        'longest' => (int) ($u->streak?->longest ?? 0),
                    ],
                ],
            ];
        })->all();

        return [
            'period' => $period,
            'start_date' => $startDate,
            'end_date' => $endDate,
            'my_rank' => $myRank,
            'entries' => $entries,
        ];
    }

    /**
     * Global top 100 non-excluded users (cached 60s) plus the viewer's own position.
     *
     * @return array<string, mixed>
     */
    public function globalLeaderboard(User $viewer, string $period = 'week'): array
    {
        [$startDate, $endDate] = $this->dateRangeForPeriod($viewer, $period);
        $cacheKey = "leaderboard:global:{$period}:{$startDate}:{$endDate}";

        $topEntries = Cache::remember(
            $cacheKey,
            self::GLOBAL_CACHE_TTL_SECONDS,
            function () use ($startDate, $endDate): array {
                $rows = DB::table('daily_steps')
                    ->join('users', 'users.id', '=', 'daily_steps.user_id')
                    ->where('users.leaderboard_excluded', false)
                    ->whereNull('users.deleted_at')
                    ->whereBetween('daily_steps.date', [$startDate, $endDate])
                    ->where('daily_steps.is_validated', true)
                    ->where('daily_steps.is_manual', false)
                    ->where(function ($q): void {
                        $q->whereIn('daily_steps.validation_status', [DailyStep::VALIDATION_CLEAN, 'approved'])
                            ->orWhereNull('daily_steps.validation_status');
                    })
                    ->groupBy('users.id')
                    ->select('users.id as user_id', DB::raw('SUM(daily_steps.steps) as total_steps'))
                    ->orderByDesc('total_steps')
                    ->orderBy('users.id')
                    ->limit(self::GLOBAL_LIMIT)
                    ->get();

                $userIds = $rows->pluck('user_id')->all();
                $usersById = User::query()
                    ->whereIn('id', $userIds)
                    ->with('streak:id,user_id,current,longest')
                    ->get()
                    ->keyBy('id');

                return $rows->values()->map(function (object $row, int $idx) use ($usersById): array {
                    /** @var User|null $u */
                    $u = $usersById->get((int) $row->user_id);

                    return [
                        'rank' => $idx + 1,
                        'steps' => (int) $row->total_steps,
                        'user' => [
                            'id' => (int) $row->user_id,
                            'name' => $u?->name,
                            'username' => $u?->username,
                            'avatar_url' => $u?->resolvedAvatarUrl(),
                            'streak' => [
                                'current' => (int) ($u?->streak?->current ?? 0),
                                'longest' => (int) ($u?->streak?->longest ?? 0),
                            ],
                        ],
                    ];
                })->all();
            },
        );

        // Exclude blocked users from the viewer's rendered top-100 slice and annotate is_me.
        $blockedLookup = array_flip($this->blockService->blockedUserIdsFor($viewer));
        $visibleEntries = array_values(array_map(
            fn (array $entry): array => [
                ...$entry,
                'is_me' => $entry['user']['id'] === $viewer->id,
            ],
            array_filter(
                $topEntries,
                fn (array $entry): bool => ! isset($blockedLookup[$entry['user']['id']]),
            ),
        ));

        // Compute viewer's own validated steps and global rank.
        $mySteps = ($this->validatedTotalsByUser([$viewer->id], $startDate, $endDate))[$viewer->id] ?? 0;

        $myRank = null;
        foreach ($visibleEntries as $entry) {
            if ($entry['user']['id'] === $viewer->id) {
                $myRank = $entry['rank'];
                break;
            }
        }

        if ($myRank === null) {
            $usersAhead = DB::table('daily_steps')
                ->join('users', 'users.id', '=', 'daily_steps.user_id')
                ->where('users.leaderboard_excluded', false)
                ->whereNull('users.deleted_at')
                ->where('users.id', '!=', $viewer->id)
                ->whereBetween('daily_steps.date', [$startDate, $endDate])
                ->where('daily_steps.is_validated', true)
                ->where('daily_steps.is_manual', false)
                ->where(function ($q): void {
                    $q->whereIn('daily_steps.validation_status', [DailyStep::VALIDATION_CLEAN, 'approved'])
                        ->orWhereNull('daily_steps.validation_status');
                })
                ->groupBy('users.id')
                ->havingRaw('SUM(daily_steps.steps) > ?', [$mySteps])
                ->pluck('users.id')
                ->count();

            $myRank = $usersAhead + 1;
        }

        return [
            'period' => $period,
            'start_date' => $startDate,
            'end_date' => $endDate,
            'my_rank' => $myRank,
            'my_steps' => $mySteps,
            'entries' => $visibleEntries,
        ];
    }

    /**
     * @return array{0: string, 1: string}
     */
    private function dateRangeForPeriod(User $viewer, string $period): array
    {
        if ($period === 'today') {
            $today = UserLocalDate::forUser($viewer);

            return [$today, $today];
        }

        [$start, $end] = $this->leagueService->currentWeek();

        return [$start->toDateString(), $end->toDateString()];
    }

    /**
     * @param  list<int>  $userIds
     * @return array<int, int>
     */
    private function validatedTotalsByUser(array $userIds, string $startDate, string $endDate): array
    {
        if ($userIds === []) {
            return [];
        }

        return DailyStep::query()
            ->whereIn('user_id', $userIds)
            ->whereBetween('date', [$startDate, $endDate])
            ->where('is_validated', true)
            ->where('is_manual', false)
            ->where(function ($q): void {
                $q->whereIn('validation_status', [DailyStep::VALIDATION_CLEAN, 'approved'])
                    ->orWhereNull('validation_status');
            })
            ->groupBy('user_id')
            ->select('user_id', DB::raw('SUM(steps) as total_steps'))
            ->pluck('total_steps', 'user_id')
            ->map(fn ($v): int => (int) $v)
            ->all();
    }
}
