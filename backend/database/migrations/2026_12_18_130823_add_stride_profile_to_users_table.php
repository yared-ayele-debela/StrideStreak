<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('username')->nullable()->unique()->after('email');
            $table->string('avatar_url')->nullable()->after('username');
            $table->string('bio', 280)->nullable()->after('avatar_url');
            $table->unsignedInteger('daily_step_goal')->default(8000)->after('bio');
            $table->string('timezone')->default('UTC')->after('daily_step_goal');
            $table->string('google_id')->nullable()->unique()->after('timezone');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropUnique(['username']);
            $table->dropUnique(['google_id']);
            $table->dropColumn(['username', 'avatar_url', 'bio', 'daily_step_goal', 'timezone', 'google_id']);
        });
    }
};
