<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Upgrade the users table with full StrideStreak foundation columns:
     * nullable password (for Google OAuth users), S3 avatar_path, daily_goal,
     * privacy flag, onboarding & last_seen timestamps, and soft deletes.
     */
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('password')->nullable()->change();
            $table->string('avatar_path')->nullable()->after('avatar_url');
            $table->unsignedInteger('daily_goal')->default(8000)->after('bio');
            $table->boolean('is_private')->default(false)->after('timezone');
            $table->timestamp('onboarding_completed_at')->nullable()->after('is_private');
            $table->timestamp('last_seen_at')->nullable()->after('onboarding_completed_at');
            $table->softDeletes();
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropSoftDeletes();
            $table->dropColumn([
                'avatar_path',
                'daily_goal',
                'is_private',
                'onboarding_completed_at',
                'last_seen_at',
            ]);
            $table->string('password')->nullable(false)->change();
        });
    }
};
