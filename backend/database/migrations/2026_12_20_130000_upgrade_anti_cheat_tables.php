<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Upgrade anti-cheat columns across step_flags, daily_steps, and users.
     */
    public function up(): void
    {
        Schema::table('step_flags', function (Blueprint $table) {
            $table->string('severity', 16)->default('medium')->change();
            $table->json('details')->nullable()->after('severity');
            $table->string('status', 20)->default('pending')->after('details');
            $table->index(['status', 'severity', 'user_id']);
        });

        Schema::table('daily_steps', function (Blueprint $table) {
            $table->boolean('is_validated')->default(true)->after('synced_at');
        });

        Schema::table('users', function (Blueprint $table) {
            $table->boolean('leaderboard_excluded')->default(false)->after('shadow_excluded');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn('leaderboard_excluded');
        });

        Schema::table('daily_steps', function (Blueprint $table) {
            $table->dropColumn('is_validated');
        });

        Schema::table('step_flags', function (Blueprint $table) {
            $table->dropIndex(['status', 'severity', 'user_id']);
            $table->dropColumn(['details', 'status']);
            $table->unsignedTinyInteger('severity')->default(1)->change();
        });
    }
};
