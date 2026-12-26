<?php

namespace Database\Seeders;

use App\Models\Badge;
use App\Models\Challenge;
use App\Models\ChallengeDailyStep;
use App\Models\ChallengeParticipant;
use App\Models\Comment;
use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\League;
use App\Models\LeagueMember;
use App\Models\LeagueTier;
use App\Models\Like;
use App\Models\Post;
use App\Models\Streak;
use App\Models\StreakDay;
use App\Models\User;
use App\Models\UserBadge;
use Carbon\CarbonImmutable;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

/**
 * Populates 200 realistic demo users with 14 days of validated steps, streaks,
 * follows, posts, engagement, active weekly leagues, badges, and step challenges
 * for end-to-end Flutter client testing.
 *
 * Usage: php artisan db:seed --class=DemoDataSeeder
 */
class DemoDataSeeder extends Seeder
{
    public const DEMO_USER_COUNT = 200;

    public function run(): void
    {
        $this->call([
            LeagueTierSeeder::class,
            BadgeSeeder::class,
        ]);

        $nowUtc = CarbonImmutable::now('UTC');
        $today = $nowUtc->toDateString();
        $weekStart = $nowUtc->startOfWeek(CarbonImmutable::MONDAY);
        $weekEnd = $weekStart->addDays(6);

        $tiers = LeagueTier::orderBy('rank_order')->get()->values();
        $badges = Badge::orderBy('sort_order')->get()->keyBy('key');
        $passwordHash = Hash::make('StrideDemo2026!');

        $timezones = ['Europe/Berlin', 'Europe/London', 'Europe/Paris', 'UTC', 'America/New_York'];
        $users = collect();

        DB::transaction(function () use (
            &$users,
            $tiers,
            $passwordHash,
            $timezones,
            $nowUtc,
        ): void {
            for ($i = 1; $i <= self::DEMO_USER_COUNT; $i++) {
                $tier = $tiers[($i - 1) % $tiers->count()];
                $goal = [6000, 8000, 10000, 12000][$i % 4];

                $user = User::updateOrCreate(
                    ['email' => sprintf('demo%03d@stridestreak.app', $i)],
                    [
                        'name' => sprintf('Walker %03d', $i),
                        'username' => sprintf('walker_%03d', $i),
                        'password' => $passwordHash,
                        'bio' => 'Daily steps & walking streaks on StrideStreak.',
                        'daily_goal' => $goal,
                        'daily_step_goal' => $goal,
                        'timezone' => $timezones[$i % count($timezones)],
                        'is_private' => ($i % 10 === 0),
                        'notifications_enabled' => true,
                        'current_tier_id' => $tier->id,
                        'onboarding_completed_at' => $nowUtc->subDays(30),
                        'email_verified_at' => $nowUtc->subDays(30),
                        'last_seen_at' => $nowUtc->subMinutes($i % 120),
                    ],
                );
                $users->push($user);
            }
        });

        // Seed 14 days of validated steps, streaks, and user total_steps in bulk batches.
        $dailyRows = [];
        $streakRows = [];
        $streakDayRows = [];
        $badgeRows = [];

        foreach ($users as $idx => $user) {
            $goal = (int) $user->daily_goal;
            $currentStreak = 0;
            $totalSteps = 0;
            $bestDay = 0;

            for ($offset = 13; $offset >= 0; $offset--) {
                $date = $nowUtc->subDays($offset)->toDateString();
                $steps = 4500 + ((($idx * 197) + ($offset * 823)) % 9500);
                $totalSteps += $steps;
                $bestDay = max($bestDay, $steps);
                $met = $steps >= $goal;
                $currentStreak = $met ? $currentStreak + 1 : 0;

                $dailyRows[] = [
                    'user_id' => $user->id,
                    'date' => $date,
                    'steps' => $steps,
                    'distance_m' => (int) round($steps * 0.76),
                    'calories' => (int) round($steps * 0.045),
                    'active_minutes' => (int) round($steps / 105),
                    'source' => 'health_connect',
                    'is_manual' => false,
                    'is_validated' => true,
                    'validation_status' => DailyStep::VALIDATION_CLEAN,
                    'synced_at' => $offset === 0 && ($idx % 8 === 0)
                        ? $nowUtc->subMinutes(5)->toDateTimeString()
                        : $nowUtc->subDays($offset)->toDateTimeString(),
                    'created_at' => $nowUtc->toDateTimeString(),
                    'updated_at' => $nowUtc->toDateTimeString(),
                ];

                $streakDayRows[] = [
                    'user_id' => $user->id,
                    'date' => $date,
                    'status' => $met ? StreakDay::STATUS_MET : StreakDay::STATUS_MISSED,
                    'created_at' => $nowUtc->toDateTimeString(),
                    'updated_at' => $nowUtc->toDateTimeString(),
                ];
            }

            $longest = max($currentStreak, ($idx % 25) + 3);
            $streakRows[] = [
                'user_id' => $user->id,
                'current' => $currentStreak,
                'longest' => $longest,
                'last_goal_date' => $currentStreak > 0 ? $today : null,
                'created_at' => $nowUtc->toDateTimeString(),
                'updated_at' => $nowUtc->toDateTimeString(),
            ];

            User::where('id', $user->id)->update(['total_steps' => $totalSteps]);

            if ($totalSteps >= 1000 && $badges->has('first_1000_steps')) {
                $badgeRows[] = [
                    'user_id' => $user->id,
                    'badge_id' => $badges['first_1000_steps']->id,
                    'earned_at' => $nowUtc->subDays(10)->toDateTimeString(),
                    'seen_at' => $nowUtc->subDays(9)->toDateTimeString(),
                    'created_at' => $nowUtc->toDateTimeString(),
                    'updated_at' => $nowUtc->toDateTimeString(),
                ];
            }
            if ($bestDay >= 10000 && $badges->has('first_10k_day')) {
                $badgeRows[] = [
                    'user_id' => $user->id,
                    'badge_id' => $badges['first_10k_day']->id,
                    'earned_at' => $nowUtc->subDays(5)->toDateTimeString(),
                    'seen_at' => null,
                    'created_at' => $nowUtc->toDateTimeString(),
                    'updated_at' => $nowUtc->toDateTimeString(),
                ];
            }
        }

        foreach (array_chunk($dailyRows, 500) as $chunk) {
            DailyStep::upsert($chunk, ['user_id', 'date'], ['steps', 'distance_m', 'calories', 'active_minutes', 'synced_at', 'is_validated', 'validation_status', 'updated_at']);
        }
        foreach (array_chunk($streakDayRows, 500) as $chunk) {
            StreakDay::upsert($chunk, ['user_id', 'date'], ['status', 'updated_at']);
        }
        foreach (array_chunk($streakRows, 200) as $chunk) {
            Streak::upsert($chunk, ['user_id'], ['current', 'longest', 'last_goal_date', 'updated_at']);
        }
        foreach (array_chunk($badgeRows, 500) as $chunk) {
            DB::table('user_badges')->insertOrIgnore($chunk);
        }

        // Seed follow graph (each demo user follows 5 peers) & sync denormalized counters.
        $followRows = [];
        $count = $users->count();
        for ($i = 0; $i < $count; $i++) {
            $follower = $users[$i];
            for ($k = 1; $k <= 5; $k++) {
                $target = $users[($i + $k) % $count];
                $followRows[] = [
                    'follower_id' => $follower->id,
                    'following_id' => $target->id,
                    'status' => Follow::STATUS_ACCEPTED,
                    'created_at' => $nowUtc->toDateTimeString(),
                    'updated_at' => $nowUtc->toDateTimeString(),
                ];
            }
        }
        foreach (array_chunk($followRows, 500) as $chunk) {
            DB::table('follows')->insertOrIgnore($chunk);
        }
        User::whereIn('id', $users->pluck('id'))->update([
            'followers_count' => 5,
            'following_count' => 5,
        ]);

        // Seed weekly leagues (~25 users per group across tiers).
        foreach ($tiers as $tier) {
            $tierUsers = $users->where('current_tier_id', $tier->id)->values();
            foreach ($tierUsers->chunk(25) as $groupIdx => $group) {
                $league = League::firstOrCreate(
                    [
                        'tier_id' => $tier->id,
                        'week_start' => $weekStart->toDateString(),
                        'group_number' => $groupIdx + 1,
                    ],
                    [
                        'tier' => $tier->name,
                        'week_end' => $weekEnd->toDateString(),
                        'status' => League::STATUS_ACTIVE,
                        'finalized' => false,
                    ],
                );

                foreach ($group as $memberUser) {
                    $weeklySteps = (int) DailyStep::where('user_id', $memberUser->id)
                        ->whereBetween('date', [$weekStart->toDateString(), $weekEnd->toDateString()])
                        ->sum('steps');

                    LeagueMember::updateOrCreate(
                        ['league_id' => $league->id, 'user_id' => $memberUser->id],
                        ['weekly_steps' => $weeklySteps, 'score_reached_at' => $nowUtc],
                    );
                }
            }
        }

        // Seed 60 posts with likes and comments for rich discover/following feeds.
        $captions = [
            'Sunrise walk by the river before work!',
            'Crushed my daily step goal on lunch break.',
            'Evening neighborhood loop — feeling great.',
            'Rainy day steps still count!',
            'New personal best this week!',
        ];
        foreach ($users->take(60) as $idx => $author) {
            $post = Post::create([
                'user_id' => $author->id,
                'type' => Post::TYPE_MANUAL,
                'caption' => $captions[$idx % count($captions)],
                'visibility' => Post::VISIBILITY_PUBLIC,
                'likes_count' => 3,
                'comments_count' => 1,
            ]);

            for ($l = 1; $l <= 3; $l++) {
                $liker = $users[($idx + $l) % $count];
                Like::firstOrCreate(['user_id' => $liker->id, 'post_id' => $post->id]);
            }

            $commenter = $users[($idx + 1) % $count];
            Comment::create([
                'user_id' => $commenter->id,
                'post_id' => $post->id,
                'body' => 'Keep that streak rolling!',
            ]);
        }

        // Seed 15 active duels & group challenges.
        for ($c = 0; $c < 15; $c++) {
            $creator = $users[$c * 4];
            $isDuel = ($c % 2 === 0);
            $challenge = Challenge::create([
                'creator_id' => $creator->id,
                'name' => $isDuel ? "Head-to-Head Dash #{$c}" : "Weekend Striders #{$c}",
                'type' => $isDuel ? Challenge::TYPE_DUEL : Challenge::TYPE_GROUP,
                'duration_days' => [3, 7, 14][$c % 3],
                'start_date' => $nowUtc->subDays(2)->toDateString(),
                'end_date' => $nowUtc->addDays(4)->toDateString(),
                'status' => Challenge::STATUS_ACTIVE,
            ]);

            $memberCount = $isDuel ? 2 : 4;
            for ($m = 0; $m < $memberCount; $m++) {
                $participant = $users[($c * 4) + $m];
                $steps = 12000 + ($m * 2500);
                ChallengeParticipant::firstOrCreate(
                    ['challenge_id' => $challenge->id, 'user_id' => $participant->id],
                    [
                        'status' => ChallengeParticipant::STATUS_ACCEPTED,
                        'total_steps' => $steps,
                        'joined_at' => $nowUtc->subDays(2),
                        'invited_at' => $nowUtc->subDays(2),
                    ],
                );
                ChallengeDailyStep::updateOrCreate(
                    ['challenge_id' => $challenge->id, 'user_id' => $participant->id, 'date' => $today],
                    ['steps' => (int) round($steps / 2)],
                );
            }
        }
    }
}
