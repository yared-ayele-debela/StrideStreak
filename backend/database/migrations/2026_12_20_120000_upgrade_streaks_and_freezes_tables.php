<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('streaks', function (Blueprint $table) {
            $table->date('last_processed_date')->nullable()->after('last_goal_date');
        });

        Schema::table('streak_freezes', function (Blueprint $table) {
            $table->unsignedInteger('earned_for_streak')->nullable()->after('used_on');
        });

        Schema::table('users', function (Blueprint $table) {
            $table->boolean('notifications_enabled')->default(true)->after('is_private');
        });
    }

    public function down(): void
    {
        Schema::table('streaks', function (Blueprint $table) {
            $table->dropColumn('last_processed_date');
        });

        Schema::table('streak_freezes', function (Blueprint $table) {
            $table->dropColumn('earned_for_streak');
        });

        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn('notifications_enabled');
        });
    }
};
