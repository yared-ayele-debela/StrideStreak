<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('league_tiers', function (Blueprint $table) {
            $table->id();
            $table->string('key', 24)->unique(); // bronze, silver, gold, platinum, diamond
            $table->string('name', 40);
            $table->unsignedTinyInteger('rank_order')->unique();
            $table->unsignedTinyInteger('promote_count')->default(5);
            $table->unsignedTinyInteger('demote_count')->default(5);
            $table->timestamps();
        });

        $now = now()->utc();
        DB::table('league_tiers')->insert([
            ['key' => 'bronze', 'name' => 'Bronze', 'rank_order' => 1, 'promote_count' => 5, 'demote_count' => 0, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'silver', 'name' => 'Silver', 'rank_order' => 2, 'promote_count' => 5, 'demote_count' => 5, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'gold', 'name' => 'Gold', 'rank_order' => 3, 'promote_count' => 5, 'demote_count' => 5, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'platinum', 'name' => 'Platinum', 'rank_order' => 4, 'promote_count' => 5, 'demote_count' => 5, 'created_at' => $now, 'updated_at' => $now],
            ['key' => 'diamond', 'name' => 'Diamond', 'rank_order' => 5, 'promote_count' => 0, 'demote_count' => 5, 'created_at' => $now, 'updated_at' => $now],
        ]);

        Schema::table('leagues', function (Blueprint $table) {
            $table->foreignId('tier_id')->nullable()->after('id')->constrained('league_tiers')->nullOnDelete();
            $table->string('status', 16)->default('active')->after('week_end'); // active | closed
            $table->index(['status', 'week_start']);
            $table->index(['tier_id', 'status', 'week_start']);
        });

        Schema::table('league_members', function (Blueprint $table) {
            $table->string('result', 16)->nullable()->after('final_rank'); // promoted | stayed | demoted
            $table->timestamp('result_seen_at')->nullable()->after('result');
            $table->timestamp('score_reached_at')->nullable()->after('weekly_steps');
            $table->unsignedSmallInteger('previous_rank')->nullable()->after('final_rank');
            $table->timestamp('previous_rank_at')->nullable()->after('previous_rank');
        });

        Schema::table('users', function (Blueprint $table) {
            $table->foreignId('current_tier_id')
                ->nullable()
                ->after('leaderboard_excluded')
                ->constrained('league_tiers')
                ->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropConstrainedForeignId('current_tier_id');
        });

        Schema::table('league_members', function (Blueprint $table) {
            $table->dropColumn([
                'result',
                'result_seen_at',
                'score_reached_at',
                'previous_rank',
                'previous_rank_at',
            ]);
        });

        Schema::table('leagues', function (Blueprint $table) {
            $table->dropIndex(['status', 'week_start']);
            $table->dropIndex(['tier_id', 'status', 'week_start']);
            $table->dropConstrainedForeignId('tier_id');
            $table->dropColumn('status');
        });

        Schema::dropIfExists('league_tiers');
    }
};
