<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('walks', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->timestamp('started_at');
            $table->timestamp('ended_at');
            $table->unsignedInteger('distance_m')->default(0);
            $table->unsignedInteger('duration_s')->default(0);
            $table->unsignedInteger('avg_pace_s_per_km')->nullable();
            $table->unsignedInteger('steps')->nullable();
            $table->unsignedInteger('calories')->nullable();
            $table->longText('route_polyline');
            $table->text('preview_polyline')->nullable();
            $table->decimal('start_lat', 10, 7)->nullable();
            $table->decimal('start_lng', 10, 7)->nullable();
            $table->json('bbox')->nullable();
            $table->boolean('is_valid')->default(true);
            $table->string('invalid_reason', 64)->nullable();
            $table->timestamps();

            $table->index(['user_id', 'started_at']);
            $table->index(['user_id', 'is_valid', 'started_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('walks');
    }
};
