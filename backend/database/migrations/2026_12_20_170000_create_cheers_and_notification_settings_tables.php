<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('cheers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('from_user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('to_user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('post_id')->nullable()->constrained('posts')->cascadeOnDelete();
            $table->string('type', 16); // clap | fire | muscle | heart
            $table->unsignedInteger('streak_days')->nullable();
            $table->date('date');
            $table->string('target_key', 48); // 'profile' or 'post:{id}' for NULL-safe uniqueness
            $table->timestamp('read_at')->nullable();
            $table->timestamps();

            $table->unique(['from_user_id', 'to_user_id', 'post_id', 'date'], 'cheers_unique_target_day');
            $table->unique(['from_user_id', 'to_user_id', 'target_key', 'date'], 'cheers_unique_target_key_day');
            $table->index(['to_user_id', 'read_at', 'created_at']);
            $table->index(['to_user_id', 'date', 'target_key']);
        });

        Schema::table('notifications', function (Blueprint $table) {
            $table->string('group_key', 120)->nullable()->after('data');
            $table->index(['user_id', 'read_at', 'created_at'], 'notifications_user_read_created_idx');
            $table->index(['user_id', 'group_key'], 'notifications_user_group_key_idx');
        });

        Schema::create('notification_settings', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained('users')->cascadeOnDelete();
            $table->boolean('streak_reminders')->default(true);
            $table->boolean('cheers')->default(true);
            $table->boolean('follows')->default(true);
            $table->boolean('challenges')->default(true);
            $table->boolean('leagues')->default(true);
            $table->boolean('likes_comments')->default(true);
            $table->string('reminder_time', 5)->default('20:00');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('notification_settings');

        Schema::table('notifications', function (Blueprint $table) {
            $table->dropIndex('notifications_user_read_created_idx');
            $table->dropIndex('notifications_user_group_key_idx');
            $table->dropColumn('group_key');
        });

        Schema::dropIfExists('cheers');
    }
};
