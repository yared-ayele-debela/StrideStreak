<?php

namespace Tests\Feature;

use App\Models\Challenge;
use App\Models\ChallengeParticipant;
use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\User;
use App\Services\ChallengeService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ChallengeTest extends TestCase
{
    use RefreshDatabase;

    public function test_friend_invite_accept_and_decline_flow(): void
    {
        $creator = User::factory()->create();
        $friendA = User::factory()->create();
        $friendB = User::factory()->create();
        Follow::create(['follower_id' => $creator->id, 'following_id' => $friendA->id, 'status' => Follow::STATUS_ACCEPTED]);
        Follow::create(['follower_id' => $creator->id, 'following_id' => $friendB->id, 'status' => Follow::STATUS_ACCEPTED]);

        Sanctum::actingAs($creator);

        $created = $this->postJson('/api/v1/challenges', [
            'name' => 'Weekend Walk',
            'type' => 'group',
            'duration_days' => 7,
            'friend_ids' => [$friendA->id, $friendB->id],
        ])->assertCreated();
        $challengeId = $created->json('data.id');

        $this->assertDatabaseHas('challenge_participants', [
            'challenge_id' => $challengeId,
            'user_id' => $friendA->id,
            'status' => 'invited',
        ]);

        Sanctum::actingAs($friendA);
        $this->postJson("/api/v1/challenges/$challengeId/accept")
            ->assertOk();
        $this->assertDatabaseHas('challenge_participants', [
            'challenge_id' => $challengeId,
            'user_id' => $friendA->id,
            'status' => 'accepted',
        ]);

        Sanctum::actingAs($friendB);
        $this->postJson("/api/v1/challenges/$challengeId/decline")
            ->assertOk();
        $this->assertDatabaseHas('challenge_participants', [
            'challenge_id' => $challengeId,
            'user_id' => $friendB->id,
            'status' => 'declined',
        ]);
    }

    public function test_winner_calculation_and_tie(): void
    {
        $a = User::factory()->create();
        $b = User::factory()->create();
        $challenge = Challenge::create([
            'creator_id' => $a->id,
            'name' => '7 Day Dash',
            'type' => Challenge::TYPE_DUEL,
            'duration_days' => 7,
            'start_date' => now()->subDays(8)->toDateString(),
            'end_date' => now()->subDay()->toDateString(),
            'status' => Challenge::STATUS_ACTIVE,
        ]);
        foreach ([$a, $b] as $user) {
            ChallengeParticipant::create([
                'challenge_id' => $challenge->id,
                'user_id' => $user->id,
                'status' => 'accepted',
                'total_steps' => 5000,
                'joined_at' => now(),
            ]);
            DailyStep::create([
                'user_id' => $user->id,
                'date' => now()->subDays(2)->toDateString(),
                'steps' => 5000,
                'is_validated' => true,
                'is_manual' => false,
                'validation_status' => 'approved',
            ]);
        }

        app(ChallengeService::class)->closeFinished();

        $challenge->refresh();
        $this->assertSame(Challenge::STATUS_COMPLETED, $challenge->status);
        $this->assertTrue($challenge->is_tie);
        $this->assertNull($challenge->winner_id);
    }

    public function test_only_creator_can_cancel(): void
    {
        $creator = User::factory()->create(['is_admin' => false]);
        $friend = User::factory()->create();
        $challenge = Challenge::create([
            'creator_id' => $creator->id,
            'name' => 'Creator Only',
            'type' => Challenge::TYPE_GROUP,
            'duration_days' => 7,
            'start_date' => now()->addDay()->toDateString(),
            'end_date' => now()->addDays(7)->toDateString(),
            'status' => Challenge::STATUS_PENDING,
        ]);
        ChallengeParticipant::create([
            'challenge_id' => $challenge->id,
            'user_id' => $friend->id,
            'status' => 'accepted',
            'joined_at' => now(),
        ]);

        Sanctum::actingAs($friend);
        $this->postJson("/api/v1/challenges/$challenge->id/cancel")
            ->assertForbidden();
    }
}
