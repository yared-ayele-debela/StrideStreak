<?php

namespace App\Services;

use App\Events\BadgeEarned;
use App\Models\AppNotification;
use App\Models\Badge;
use App\Models\Challenge;
use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\LeagueMember;
use App\Models\Post;
use App\Models\Streak;
use App\Models\User;
use App\Models\UserBadge;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

/**
 * Data-driven badge evaluation engine.
 *
 * Adding a new badge only requires inserting a row in `badges` with a supported
 * `rule_type` and `threshold`. Concurrency-safe awards use `insertOrIgnore` on
 * the `(user_id, badge_id)` unique index.
 */
class BadgeService
{
    public const TRIGGER_STEPS = 'steps_synced';
    public const TRIGGER_STREAK = 'streak_milestone';
    public const TRIGGER_CHALLENGE = 'challenge_won';
    public const TRIGGER_LEAGUE = 'league_promoted';
    public const TRIGGER_POST = 'post_created';
    public const TRIGGER_FOLLOWER = 'follower_gained';
    public const TRIGGER_ALL = 'all';

    public function __construct(
        private readonly NotificationService $notificationService,
    ) {}

    /**
     * Recompute and persist denormalized `users.total_steps` using ONLY validated,
     * non-manual daily steps.
     */
    public function syncUserTotalSteps(User $user): int
    {
        $total = (int) DailyStep::query()
            ->where('user_id', $user->id)
            ->where('is_validated', true)
            ->where('is_manual', false)
            ->where(function ($q): void {
                $q->whereIn('validation_status', [DailyStep::VALIDATION_CLEAN, 'approved'])
                    ->orWhereNull('validation_status');
            })
            ->sum('steps');

        $user->forceFill(['total_steps' => $total])->saveQuietly();

        return $total;
    }

    /**
     * Evaluate unearned badges matching `$trigger` for `$user` and award any
     * whose threshold is satisfied (concurrency-safe via `insertOrIgnore`).
     *
     * @return Collection<int, Badge>
     */
    public function evaluate(User $user, string $trigger = self::TRIGGER_ALL): Collection
    {
        $ruleTypes = $this->ruleTypesForTrigger($trigger);

        $earnedIds = UserBadge::query()
            ->where('user_id', $user->id)
            ->pluck('badge_id')
            ->all();

        $candidates = Badge::query()
            ->when($ruleTypes !== null, fn ($q) => $q->whereIn('rule_type', $ruleTypes))
            ->when($earnedIds !== [], fn ($q) => $q->whereNotIn('id', $earnedIds))
            ->orderBy('sort_order')
            ->get();

        if ($candidates->isEmpty()) {
            return collect();
        }

        $metricsCache = [];
        $newlyAwarded = collect();
        $nowUtc = now()->utc();

        foreach ($candidates as $badge) {
            if (! array_key_exists($badge->rule_type, $metricsCache)) {
                $metricsCache[$badge->rule_type] = $this->metricForRuleType($user, $badge->rule_type);
            }

            if ($metricsCache[$badge->rule_type] < $badge->threshold) {
                continue;
            }

            // Concurrency-safe insert on unique (user_id, badge_id).
            $inserted = DB::table('user_badges')->insertOrIgnore([
                'user_id' => $user->id,
                'badge_id' => $badge->id,
                'earned_at' => $nowUtc,
                'seen_at' => null,
                'created_at' => $nowUtc,
                'updated_at' => $nowUtc,
            ]);

            if ($inserted !== 1) {
                continue;
            }

            $userBadge = UserBadge::query()
                ->where('user_id', $user->id)
                ->where('badge_id', $badge->id)
                ->first();

            if ($userBadge === null) {
                continue;
            }

            $newlyAwarded->push($badge);

            event(new BadgeEarned($user, $badge, $userBadge));

            $this->notificationService->notify(
                user: $user,
                type: AppNotification::TYPE_BADGE_EARNED,
                data: [
                    'badge_id' => $badge->id,
                    'badge_key' => $badge->key,
                    'badge_name' => $badge->name,
                    'tier' => $badge->tier,
                ],
                push: true,
                title: 'Badge unlocked!',
                body: "You unlocked the \"{$badge->name}\" badge!",
            );

            // Auto-publish a `type = badge` feed post ONLY for major badges.
            if ($badge->isMajor()) {
                Post::create([
                    'user_id' => $user->id,
                    'type' => Post::TYPE_BADGE,
                    'caption' => "Unlocked the {$badge->name} badge!",
                    'meta' => [
                        'badge_id' => $badge->id,
                        'badge_key' => $badge->key,
                        'badge_name' => $badge->name,
                        'tier' => $badge->tier,
                    ],
                    'visibility' => $user->is_private
                        ? Post::VISIBILITY_FOLLOWERS
                        : Post::VISIBILITY_PUBLIC,
                ]);
            }
        }

        return $newlyAwarded;
    }

    /**
     * Return all badges with earned status, timestamps, and progress for $user.
     *
     * @return list<array<string, mixed>>
     */
    public function allBadgesWithProgress(User $user): array
    {
        $badges = Badge::query()->orderBy('sort_order')->orderBy('id')->get();
        $earnedMap = UserBadge::query()
            ->where('user_id', $user->id)
            ->get()
            ->keyBy('badge_id');

        $metricsCache = [];

        return $badges->map(function (Badge $badge) use ($user, $earnedMap, &$metricsCache): array {
            if (! array_key_exists($badge->rule_type, $metricsCache)) {
                $metricsCache[$badge->rule_type] = $this->metricForRuleType($user, $badge->rule_type);
            }

            /** @var UserBadge|null $earned */
            $earned = $earnedMap->get($badge->id);
            $current = $metricsCache[$badge->rule_type];
            $threshold = max(1, (int) $badge->threshold);
            $effectiveCurrent = $earned !== null ? max($current, $threshold) : min($current, $threshold);
            $percent = round(min(100.0, ($effectiveCurrent / $threshold) * 100), 1);

            return [
                'id' => $badge->id,
                'key' => $badge->key,
                'name' => $badge->name,
                'description' => $badge->description,
                'icon' => $badge->icon,
                'rule_type' => $badge->rule_type,
                'threshold' => $threshold,
                'tier' => $badge->tier,
                'sort_order' => (int) $badge->sort_order,
                'earned' => $earned !== null,
                'earned_at' => $earned?->earned_at?->utc()->toIso8601ZuluString(),
                'seen_at' => $earned?->seen_at?->utc()->toIso8601ZuluString(),
                'progress' => [
                    'current' => $current,
                    'threshold' => $threshold,
                    'percent' => $percent,
                ],
            ];
        })->all();
    }

    /**
     * Compute current validated metric value for a badge rule_type.
     */
    public function metricForRuleType(User $user, string $ruleType): int
    {
        return match ($ruleType) {
            Badge::RULE_TOTAL_STEPS => max(
                (int) ($user->total_steps ?? 0),
                (int) DailyStep::query()
                    ->where('user_id', $user->id)
                    ->where('is_validated', true)
                    ->where('is_manual', false)
                    ->where(function ($q): void {
                        $q->whereIn('validation_status', [DailyStep::VALIDATION_CLEAN, 'approved'])
                            ->orWhereNull('validation_status');
                    })
                    ->sum('steps'),
            ),

            Badge::RULE_DAY_STEPS => (int) (DailyStep::query()
                ->where('user_id', $user->id)
                ->where('is_validated', true)
                ->where('is_manual', false)
                ->where(function ($q): void {
                    $q->whereIn('validation_status', [DailyStep::VALIDATION_CLEAN, 'approved'])
                        ->orWhereNull('validation_status');
                })
                ->max('steps') ?? 0),

            Badge::RULE_STREAK => (function () use ($user): int {
                $streak = Streak::where('user_id', $user->id)->first(['current', 'longest']);

                return $streak !== null
                    ? max((int) $streak->current, (int) $streak->longest)
                    : 0;
            })(),

            Badge::RULE_CHALLENGE_WINS => Challenge::query()
                ->where('status', Challenge::STATUS_COMPLETED)
                ->where('winner_id', $user->id)
                ->where('is_tie', false)
                ->count(),

            Badge::RULE_LEAGUE_PROMOTIONS => LeagueMember::query()
                ->where('user_id', $user->id)
                ->where('result', LeagueMember::RESULT_PROMOTED)
                ->count(),

            Badge::RULE_POSTS => Post::query()
                ->where('user_id', $user->id)
                ->whereIn('type', [Post::TYPE_MANUAL, Post::TYPE_WALK])
                ->count(),

            Badge::RULE_FOLLOWERS => max(
                (int) ($user->followers_count ?? 0),
                Follow::query()
                    ->where('following_id', $user->id)
                    ->where('status', Follow::STATUS_ACCEPTED)
                    ->count(),
            ),

            default => 0,
        };
    }

    /**
     * @return list<string>|null
     */
    private function ruleTypesForTrigger(string $trigger): ?array
    {
        return match ($trigger) {
            self::TRIGGER_STEPS => [Badge::RULE_TOTAL_STEPS, Badge::RULE_DAY_STEPS],
            self::TRIGGER_STREAK => [Badge::RULE_STREAK],
            self::TRIGGER_CHALLENGE => [Badge::RULE_CHALLENGE_WINS],
            self::TRIGGER_LEAGUE => [Badge::RULE_LEAGUE_PROMOTIONS],
            self::TRIGGER_POST => [Badge::RULE_POSTS],
            self::TRIGGER_FOLLOWER => [Badge::RULE_FOLLOWERS],
            default => null,
        };
    }
}
