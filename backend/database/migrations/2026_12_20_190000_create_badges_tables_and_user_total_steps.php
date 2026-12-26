<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('badges', function (Blueprint $table) {
            $table->id();
            $table->string('key', 64)->unique();
            $table->string('name', 80);
            $table->string('description', 255);
            $table->string('icon', 64);
            $table->string('rule_type', 32); // total_steps | streak | day_steps | challenge_wins | league_promotions | posts | followers
            $table->unsignedBigInteger('threshold');
            $table->string('tier', 16)->default('bronze'); // bronze | silver | gold
            $table->unsignedSmallInteger('sort_order')->default(0);
            $table->timestamps();

            $table->index(['rule_type', 'threshold']);
        });

        Schema::create('user_badges', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('badge_id')->constrained('badges')->cascadeOnDelete();
            $table->timestamp('earned_at');
            $table->timestamp('seen_at')->nullable();
            $table->timestamps();

            $table->unique(['user_id', 'badge_id']);
            $table->index(['user_id', 'seen_at']);
        });

        Schema::table('users', function (Blueprint $table) {
            $table->unsignedBigInteger('total_steps')->default(0)->after('following_count');
        });

        $now = now()->utc();
        DB::table('badges')->insert([
            ['key' => 'first_1000_steps', 'name' => 'First 1,000 Steps', 'description' => 'Walk your first 1,000 validated steps.', 'icon' => 'footprints', 'rule_type' => 'total_steps', 'threshold' => 1000, 'tier' => 'bronze', 'sort_order' => 1, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'first_10k_day', 'name' => 'First 10k Day', 'description' => 'Reach 10,000 validated steps in a single day.', 'icon' => 'sun', 'rule_type' => 'day_steps', 'threshold' => 10000, 'tier' => 'bronze', 'sort_order' => 2, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'streak_7', 'name' => '7-Day Streak', 'description' => 'Maintain a walking streak for 7 consecutive days.', 'icon' => 'flame', 'rule_type' => 'streak', 'threshold' => 7, 'tier' => 'bronze', 'sort_order' => 3, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'streak_30', 'name' => '30-Day Streak', 'description' => 'Maintain a walking streak for 30 consecutive days.', 'icon' => 'flame_silver', 'rule_type' => 'streak', 'threshold' => 30, 'tier' => 'silver', 'sort_order' => 4, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'streak_100', 'name' => '100-Day Streak', 'description' => 'Maintain a walking streak for 100 consecutive days.', 'icon' => 'flame_gold', 'rule_type' => 'streak', 'threshold' => 100, 'tier' => 'gold', 'sort_order' => 5, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'streak_365', 'name' => '365-Day Streak', 'description' => 'Walk every single day for a full year.', 'icon' => 'crown', 'rule_type' => 'streak', 'threshold' => 365, 'tier' => 'gold', 'sort_order' => 6, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'challenge_winner', 'name' => 'Challenge Winner', 'description' => 'Win a step challenge against friends.', 'icon' => 'trophy', 'rule_type' => 'challenge_wins', 'threshold' => 1, 'tier' => 'silver', 'sort_order' => 7, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'league_promotion', 'name' => 'League Promotion', 'description' => 'Earn promotion to a higher weekly league tier.', 'icon' => 'arrow_up_circle', 'rule_type' => 'league_promotions', 'threshold' => 1, 'tier' => 'silver', 'sort_order' => 8, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'total_100k_steps', 'name' => '100k Total Steps', 'description' => 'Accumulate 100,000 lifetime validated steps.', 'icon' => 'medal_silver', 'rule_type' => 'total_steps', 'threshold' => 100000, 'tier' => 'silver', 'sort_order' => 9, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'total_1m_steps', 'name' => '1M Total Steps', 'description' => 'Accumulate 1,000,000 lifetime validated steps.', 'icon' => 'medal_gold', 'rule_type' => 'total_steps', 'threshold' => 1000000, 'tier' => 'gold', 'sort_order' => 10, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'first_post', 'name' => 'First Post', 'description' => 'Share your first walking update with the community.', 'icon' => 'camera', 'rule_type' => 'posts', 'threshold' => 1, 'tier' => 'bronze', 'sort_order' => 11, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'followers_10', 'name' => '10 Followers', 'description' => 'Inspire 10 walkers to follow your journey.', 'icon' => 'users', 'rule_type' => 'followers', 'threshold' => 10, 'tier' => 'silver', 'sort_order' => 12, 'created_at' => $now, 'updated_at' => $now],
        ]);
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn('total_steps');
        });

        Schema::dropIfExists('user_badges');
        Schema::dropIfExists('badges');
    }
};
