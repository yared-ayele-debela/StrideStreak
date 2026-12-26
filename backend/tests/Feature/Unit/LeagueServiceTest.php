<?php

namespace Tests\Feature\Unit;

use App\Models\League;
use App\Models\LeagueMember;
use App\Models\LeagueTier;
use App\Models\User;
use App\Services\LeagueService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class LeagueServiceTest extends TestCase
{
    use RefreshDatabase;

    public function test_promotion_and_demotion_are_assigned(): void
    {
        $service = app(LeagueService::class);
        [$start, $end] = $service->currentWeek();
        $gold = LeagueTier::byKeyOrName('gold');
        $platinum = LeagueTier::byKeyOrName('platinum');
        $silver = LeagueTier::byKeyOrName('silver');

        $league = League::create([
            'tier_id' => $gold->id,
            'tier' => $gold->name,
            'week_start' => $start->toDateString(),
            'week_end' => $end->toDateString(),
            'status' => League::STATUS_ACTIVE,
        ]);

        foreach (range(1, 12) as $index) {
            $user = User::factory()->create(['current_tier_id' => $gold->id]);
            LeagueMember::create([
                'league_id' => $league->id,
                'user_id' => $user->id,
                'weekly_steps' => $index * 1000,
                'score_reached_at' => now()->subMinutes(20 - $index),
            ]);
        }

        $service->finalizeWeek();

        $topMember = $league->members()->orderByDesc('weekly_steps')->first();
        $bottomMember = $league->members()->orderBy('weekly_steps')->first();

        $this->assertSame(1, $topMember->fresh()->final_rank);
        $this->assertSame(LeagueMember::RESULT_PROMOTED, $topMember->fresh()->result);
        $this->assertSame($platinum->id, $topMember->user->fresh()->current_tier_id);

        $this->assertSame(12, $bottomMember->fresh()->final_rank);
        $this->assertSame(LeagueMember::RESULT_DEMOTED, $bottomMember->fresh()->result);
        $this->assertSame($silver->id, $bottomMember->user->fresh()->current_tier_id);

        $this->assertTrue($league->fresh()->finalized);
        $this->assertSame(League::STATUS_CLOSED, $league->fresh()->status);
    }

    public function test_new_users_start_in_bronze_and_are_split_into_groups(): void
    {
        $service = app(LeagueService::class);
        foreach (range(1, 65) as $index) {
            $user = User::factory()->create();
            $service->ensureMembership($user, 1500);
        }

        $start = $service->currentWeek()[0];
        $bronze = League::where('tier', 'Bronze')
            ->whereDate('week_start', $start->toDateString())
            ->get();

        $this->assertCount(3, $bronze);
        foreach ($bronze as $group) {
            $this->assertLessThanOrEqual(30, $group->members()->count());
        }
    }
}
