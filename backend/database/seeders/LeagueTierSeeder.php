<?php

namespace Database\Seeders;

use App\Models\LeagueTier;
use Illuminate\Database\Seeder;

class LeagueTierSeeder extends Seeder
{
    public function run(): void
    {
        $tiers = [
            ['key' => 'bronze', 'name' => 'Bronze', 'rank_order' => 1, 'promote_count' => 5, 'demote_count' => 0],
            ['key' => 'silver', 'name' => 'Silver', 'rank_order' => 2, 'promote_count' => 5, 'demote_count' => 5],
            ['key' => 'gold', 'name' => 'Gold', 'rank_order' => 3, 'promote_count' => 5, 'demote_count' => 5],
            ['key' => 'platinum', 'name' => 'Platinum', 'rank_order' => 4, 'promote_count' => 5, 'demote_count' => 5],
            ['key' => 'diamond', 'name' => 'Diamond', 'rank_order' => 5, 'promote_count' => 0, 'demote_count' => 5],
        ];

        foreach ($tiers as $tier) {
            LeagueTier::updateOrCreate(
                ['key' => $tier['key']],
                $tier,
            );
        }
    }
}
