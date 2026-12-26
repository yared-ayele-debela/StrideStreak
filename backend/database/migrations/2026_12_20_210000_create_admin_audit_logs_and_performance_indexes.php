<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('admin_audit_logs', function (Blueprint $table) {
            $table->id();
            $table->foreignId('admin_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('action', 64);
            $table->string('target_type', 64)->nullable();
            $table->unsignedBigInteger('target_id')->nullable();
            $table->json('meta')->nullable();
            $table->string('ip_address', 45)->nullable();
            $table->timestamps();

            $table->index(['admin_id', 'created_at']);
            $table->index(['target_type', 'target_id']);
        });

        // Composite indexes tuned for feed, follow graph, step sync, and "walking now" queries.
        Schema::table('daily_steps', function (Blueprint $table) {
            $table->index(['user_id', 'is_validated', 'is_manual', 'date'], 'daily_steps_validated_window_idx');
            $table->index('synced_at', 'daily_steps_synced_at_idx');
        });

        Schema::table('follows', function (Blueprint $table) {
            $table->index(['follower_id', 'status', 'following_id'], 'follows_follower_status_idx');
        });

        Schema::table('posts', function (Blueprint $table) {
            $table->index(['user_id', 'visibility', 'created_at'], 'posts_user_visibility_created_idx');
        });
    }

    public function down(): void
    {
        Schema::table('posts', function (Blueprint $table) {
            $table->dropIndex('posts_user_visibility_created_idx');
        });

        Schema::table('follows', function (Blueprint $table) {
            $table->dropIndex('follows_follower_status_idx');
        });

        Schema::table('daily_steps', function (Blueprint $table) {
            $table->dropIndex('daily_steps_validated_window_idx');
            $table->dropIndex('daily_steps_synced_at_idx');
        });

        Schema::dropIfExists('admin_audit_logs');
    }
};
