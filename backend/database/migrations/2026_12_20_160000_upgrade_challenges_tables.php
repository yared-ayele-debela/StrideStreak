<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('challenges', function (Blueprint $table) {
            $table->string('type', 16)->default('group')->after('name'); // duel | group
            $table->unsignedTinyInteger('duration_days')->default(7)->after('type'); // 3 | 7 | 14
            $table->string('share_code', 24)->nullable()->unique()->after('is_tie');
            $table->date('start_date')->nullable()->change();
            $table->date('end_date')->nullable()->change();
            $table->string('status', 20)->default('pending')->change(); // pending | active | completed | cancelled

            $table->index(['status', 'end_date']);
            $table->index(['status', 'start_date']);
        });

        Schema::table('challenge_participants', function (Blueprint $table) {
            $table->timestamp('joined_at')->nullable()->after('total_steps');
            $table->timestamp('invited_at')->nullable()->after('joined_at');

            $table->index(['user_id', 'status']);
        });

        Schema::create('challenge_daily_steps', function (Blueprint $table) {
            $table->id();
            $table->foreignId('challenge_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('date');
            $table->unsignedInteger('steps')->default(0);
            $table->timestamps();

            $table->unique(['challenge_id', 'user_id', 'date']);
            $table->index(['challenge_id', 'date']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('challenge_daily_steps');

        Schema::table('challenge_participants', function (Blueprint $table) {
            $table->dropIndex(['user_id', 'status']);
            $table->dropColumn(['joined_at', 'invited_at']);
        });

        Schema::table('challenges', function (Blueprint $table) {
            $table->dropIndex(['status', 'end_date']);
            $table->dropIndex(['status', 'start_date']);
            $table->dropUnique(['share_code']);
            $table->dropColumn(['type', 'duration_days', 'share_code']);
        });
    }
};
