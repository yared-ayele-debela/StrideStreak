<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Add health sync metrics and metadata columns to daily_steps.
     * Note: unique(user_id, date) already exists from the initial migration
     * and provides the composite lookup index for (user_id, date).
     */
    public function up(): void
    {
        Schema::table('daily_steps', function (Blueprint $table) {
            $table->unsignedInteger('distance_m')->nullable()->after('steps');
            $table->unsignedInteger('calories')->nullable()->after('distance_m');
            $table->unsignedInteger('active_minutes')->nullable()->after('calories');
            $table->boolean('is_manual')->default(false)->after('source');
            $table->timestamp('synced_at')->nullable()->after('is_manual');
        });
    }

    public function down(): void
    {
        Schema::table('daily_steps', function (Blueprint $table) {
            $table->dropColumn([
                'distance_m',
                'calories',
                'active_minutes',
                'is_manual',
                'synced_at',
            ]);
        });
    }
};
