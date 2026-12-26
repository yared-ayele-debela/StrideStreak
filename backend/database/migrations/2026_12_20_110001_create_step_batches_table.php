<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Hourly step granularity per user/local date, used by anti-cheat checks
     * and intra-day activity analytics.
     */
    public function up(): void
    {
        Schema::create('step_batches', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->date('date');
            $table->unsignedTinyInteger('hour'); // 0..23 in user's local timezone
            $table->unsignedInteger('steps')->default(0);
            $table->string('source', 32)->default('pedometer');
            $table->timestamp('recorded_at');
            $table->timestamps();

            $table->unique(['user_id', 'date', 'hour']);
            $table->index(['user_id', 'date']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('step_batches');
    }
};
