<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Production index optimizations derived from EXPLAIN analysis across
     * feed, search, steps sync, league ranking, global leaderboard, and badges.
     */
    public function up(): void
    {
        // 1. Global leaderboard covering index: range-scan only validated steps in the 7-day window.
        Schema::table('daily_steps', function (Blueprint $table) {
            $table->index(
                ['is_validated', 'is_manual', 'date', 'user_id', 'steps'],
                'daily_steps_global_lb_covering_idx',
            );
        });

        // 2. League ranking index: eliminates filesort / temp B-tree on MySQL fallback & hourly snapshot.
        Schema::table('league_members', function (Blueprint $table) {
            $table->index(
                ['league_id', 'weekly_steps', 'score_reached_at', 'id'],
                'league_members_ranking_idx',
            );
            $table->index(['user_id', 'result'], 'league_members_user_result_idx');
        });

        // 3. Following feed index including id tie-breaker for cursor pagination stability.
        Schema::table('posts', function (Blueprint $table) {
            $table->index(['user_id', 'created_at', 'id'], 'posts_following_cursor_idx');
        });

        // 4. Users visibility/exclusion indexes for discover feed & leaderboard joins.
        Schema::table('users', function (Blueprint $table) {
            $table->index(['leaderboard_excluded', 'deleted_at', 'id'], 'users_leaderboard_eligible_idx');
            $table->index(['is_private', 'deleted_at', 'id'], 'users_public_discover_idx');
        });

        // 5. Challenge wins lookup index for BadgeService evaluation.
        Schema::table('challenges', function (Blueprint $table) {
            $table->index(['status', 'winner_id', 'is_tie'], 'challenges_winner_badge_idx');
        });
    }

    public function down(): void
    {
        Schema::table('challenges', function (Blueprint $table) {
            $table->dropIndex('challenges_winner_badge_idx');
        });

        Schema::table('users', function (Blueprint $table) {
            $table->dropIndex('users_leaderboard_eligible_idx');
            $table->dropIndex('users_public_discover_idx');
        });

        Schema::table('posts', function (Blueprint $table) {
            $table->dropIndex('posts_following_cursor_idx');
        });

        Schema::table('league_members', function (Blueprint $table) {
            $table->dropIndex('league_members_ranking_idx');
            $table->dropIndex('league_members_user_result_idx');
        });

        Schema::table('daily_steps', function (Blueprint $table) {
            $table->dropIndex('daily_steps_global_lb_covering_idx');
        });
    }
};
