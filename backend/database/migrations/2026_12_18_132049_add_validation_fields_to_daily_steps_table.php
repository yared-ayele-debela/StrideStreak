<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('daily_steps', function (Blueprint $table) {
            $table->string('source')->nullable()->after('steps');
            $table->string('device_id', 128)->nullable()->after('source');
            $table->timestamp('batch_start_at')->nullable()->after('device_id');
            $table->timestamp('batch_end_at')->nullable()->after('batch_start_at');
            $table->string('validation_status', 20)->default('approved')->after('batch_end_at');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('daily_steps', function (Blueprint $table) {
            $table->dropColumn([
                'source', 'device_id', 'batch_start_at', 'batch_end_at', 'validation_status',
            ]);
        });
    }
};
