<?php

namespace Database\Seeders;

use App\Models\Badge;
use Illuminate\Database\Seeder;

class BadgeSeeder extends Seeder
{
    public function run(): void
    {
        $badges = [
            ['key' => 'first_1000_steps', 'name' => 'First 1,000 Steps', 'description' => 'Walk your first 1,000 validated steps.', 'icon' => 'footprints', 'rule_type' => 'total_steps', 'threshold' => 1000, 'tier' => 'bronze', 'sort_order' => 1],
            ['key' => 'first_10k_day', 'name' => 'First 10k Day', 'description' => 'Reach 10,000 validated steps in a single day.', 'icon' => 'sun', 'rule_type' => 'day_steps', 'threshold' => 10000, 'tier' => 'bronze', 'sort_order' => 2],
            ['key' => 'streak_7', 'name' => '7-Day Streak', 'description' => 'Maintain a walking streak for 7 consecutive days.', 'icon' => 'flame', 'rule_type' => 'streak', 'threshold' => 7, 'tier' => 'bronze', 'sort_order' => 3],
            ['key' => 'streak_30', 'name' => '30-Day Streak', 'description' => 'Maintain a walking streak for 30 consecutive days.', 'icon' => 'flame_silver', 'rule_type' => 'streak', 'threshold' => 30, 'tier' => 'silver', 'sort_order' => 4],
            ['key' => 'streak_100', 'name' => '100-Day Streak', 'description' => 'Maintain a walking streak for 100 consecutive days.', 'icon' => 'flame_gold', 'rule_type' => 'streak', 'threshold' => 100, 'tier' => 'gold', 'sort_order' => 5],
            ['key' => 'streak_365', 'name' => '365-Day Streak', 'description' => 'Walk every single day for a full year.', 'icon' => 'crown', 'rule_type' => 'streak', 'threshold' => 365, 'tier' => 'gold', 'sort_order' => 6],
            ['key' => 'challenge_winner', 'name' => 'Challenge Winner', 'description' => 'Win a step challenge against friends.', 'icon' => 'trophy', 'rule_type' => 'challenge_wins', 'threshold' => 1, 'tier' => 'silver', 'sort_order' => 7],
            ['key' => 'league_promotion', 'name' => 'League Promotion', 'description' => 'Earn promotion to a higher weekly league tier.', 'icon' => 'arrow_up_circle', 'rule_type' => 'league_promotions', 'threshold' => 1, 'tier' => 'silver', 'sort_order' => 8],
            ['key' => 'total_100k_steps', 'name' => '100k Total Steps', 'description' => 'Accumulate 100,000 lifetime validated steps.', 'icon' => 'medal_silver', 'rule_type' => 'total_steps', 'threshold' => 100000, 'tier' => 'silver', 'sort_order' => 9],
            ['key' => 'total_1m_steps', 'name' => '1M Total Steps', 'description' => 'Accumulate 1,000,000 lifetime validated steps.', 'icon' => 'medal_gold', 'rule_type' => 'total_steps', 'threshold' => 1000000, 'tier' => 'gold', 'sort_order' => 10],
            ['key' => 'first_post', 'name' => 'First Post', 'description' => 'Share your first walking update with the community.', 'icon' => 'camera', 'rule_type' => 'posts', 'threshold' => 1, 'tier' => 'bronze', 'sort_order' => 11],
            ['key' => 'followers_10', 'name' => '10 Followers', 'description' => 'Inspire 10 walkers to follow your journey.', 'icon' => 'users', 'rule_type' => 'followers', 'threshold' => 10, 'tier' => 'silver', 'sort_order' => 12],
        ];

        foreach ($badges as $badge) {
            Badge::updateOrCreate(['key' => $badge['key']], $badge);
        }
    }
}
