<?php

namespace App\Services;

use App\Events\ChallengeStandingsUpdated;
use App\Events\ChallengeWon;
use App\Models\AppNotification;
use App\Models\Challenge;
use App\Models\ChallengeDailyStep;
use App\Models\ChallengeParticipant;
use App\Models\DailyStep;
use App\Models\Follow;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Core service for head-to-head (duel) and group step challenges:
 *  - Friend-only invites (followed/mutual, excluding blocked), max 10 participants (duel = 2)
 *  - Duel starts on invitee acceptance; group starts on creator's chosen start_date
 *  - 48-hour invite expiry
 *  - Transactional validated-step syncing into challenge_daily_steps & total_steps
 *  - Live Reverb standings broadcasts on private-challenges.{id}
 *  - Idempotent hourly lifecycle processor (activates due groups, expires invites,
 *    completes finished challenges, fires ChallengeWon, queues pushes to everyone)
 */
class ChallengeService
{
    public function __construct(
        private readonly BlockService $blockService,
        private readonly NotificationDispatcher $notifications,
    ) {}

    /**
     * Create a duel or group challenge and invite eligible friends.
     *
     * @param  array{name: string, type?: string, duration_days: int, friend_ids?: list<int>, start_date?: ?string}  $data
     */
    public function createChallenge(User $creator, array $data): Challenge
    {
        $type = $data['type'] ?? Challenge::TYPE_GROUP;
        $durationDays = (int) $data['duration_days'];
        $friendIds = array_values(array_unique(array_map('intval', $data['friend_ids'] ?? [])));

        $this->assertValidFriendList($creator, $friendIds, $type, currentNonDeclinedCount: 1);

        $todayUtc = CarbonImmutable::now('UTC')->toDateString();

        if ($type === Challenge::TYPE_DUEL) {
            $status = Challenge::STATUS_PENDING;
            $startDate = null;
            $endDate = null;
        } else {
            $chosenStart = isset($data['start_date']) && $data['start_date'] !== ''
                ? CarbonImmutable::parse($data['start_date'], 'UTC')->toDateString()
                : $todayUtc;
            $startDate = $chosenStart;
            $endDate = CarbonImmutable::parse($chosenStart, 'UTC')
                ->addDays($durationDays - 1)
                ->toDateString();
            $status = $chosenStart <= $todayUtc
                ? Challenge::STATUS_ACTIVE
                : Challenge::STATUS_PENDING;
        }

        $nowUtc = CarbonImmutable::now('UTC');

        /** @var Challenge $challenge */
        $challenge = DB::transaction(function () use (
            $creator,
            $data,
            $type,
            $durationDays,
            $startDate,
            $endDate,
            $status,
            $friendIds,
            $nowUtc,
        ): Challenge {
            $challenge = Challenge::create([
                'creator_id' => $creator->id,
                'name' => trim($data['name']),
                'type' => $type,
                'duration_days' => $durationDays,
                'start_date' => $startDate,
                'end_date' => $endDate,
                'status' => $status,
                'winner_id' => null,
                'is_tie' => false,
            ]);

            ChallengeParticipant::create([
                'challenge_id' => $challenge->id,
                'user_id' => $creator->id,
                'status' => ChallengeParticipant::STATUS_ACCEPTED,
                'total_steps' => 0,
                'joined_at' => $nowUtc,
                'invited_at' => $nowUtc,
            ]);

            foreach ($friendIds as $friendId) {
                ChallengeParticipant::create([
                    'challenge_id' => $challenge->id,
                    'user_id' => $friendId,
                    'status' => ChallengeParticipant::STATUS_INVITED,
                    'total_steps' => 0,
                    'joined_at' => null,
                    'invited_at' => $nowUtc,
                ]);
            }

            if ($status === Challenge::STATUS_ACTIVE) {
                $this->recalculateParticipantStepsInTransaction($creator, $challenge);
            }

            return $challenge;
        });

        // Notify all invited friends.
        $invitees = User::whereIn('id', $friendIds)->get();
        foreach ($invitees as $invitee) {
            $this->notifications->send(
                recipient: $invitee,
                type: AppNotification::TYPE_CHALLENGE_INVITE,
                title: 'New step challenge invite',
                body: "{$creator->name} invited you to \"{$challenge->name}\" ({$challenge->duration_days} days).",
                actor: $creator,
                data: [
                    'challenge_id' => $challenge->id,
                    'type' => $challenge->type,
                ],
            );
        }

        if ($challenge->status === Challenge::STATUS_ACTIVE) {
            $this->forgetHomeCache([$creator->id]);
        }

        return $challenge->fresh(['creator', 'participants.user.streak:id,user_id,current,longest']);
    }

    /**
     * Invite additional friends to a challenge before it starts.
     *
     * @param  list<int>  $friendIds
     */
    public function inviteFriends(User $creator, Challenge $challenge, array $friendIds): Challenge
    {
        if ($challenge->status !== Challenge::STATUS_PENDING || $challenge->hasStarted()) {
            throw ValidationException::withMessages([
                'challenge' => ['Friends can only be invited before the challenge starts.'],
            ]);
        }

        $friendIds = array_values(array_unique(array_map('intval', $friendIds)));

        $existingUserIds = $challenge->participants()
            ->whereIn('status', [ChallengeParticipant::STATUS_ACCEPTED, ChallengeParticipant::STATUS_INVITED])
            ->pluck('user_id')
            ->all();

        $newFriendIds = array_values(array_diff($friendIds, $existingUserIds));
        if ($newFriendIds === []) {
            return $challenge->fresh(['creator', 'participants.user.streak:id,user_id,current,longest']);
        }

        $this->assertValidFriendList(
            creator: $creator,
            friendIds: $newFriendIds,
            type: $challenge->type,
            currentNonDeclinedCount: count($existingUserIds),
        );

        $nowUtc = CarbonImmutable::now('UTC');

        DB::transaction(function () use ($challenge, $newFriendIds, $nowUtc): void {
            foreach ($newFriendIds as $friendId) {
                ChallengeParticipant::updateOrCreate(
                    [
                        'challenge_id' => $challenge->id,
                        'user_id' => $friendId,
                    ],
                    [
                        'status' => ChallengeParticipant::STATUS_INVITED,
                        'total_steps' => 0,
                        'joined_at' => null,
                        'invited_at' => $nowUtc,
                    ],
                );
            }
        });

        $invitees = User::whereIn('id', $newFriendIds)->get();
        foreach ($invitees as $invitee) {
            $this->notifications->send(
                recipient: $invitee,
                type: AppNotification::TYPE_CHALLENGE_INVITE,
                title: 'New step challenge invite',
                body: "{$creator->name} invited you to \"{$challenge->name}\".",
                actor: $creator,
                data: ['challenge_id' => $challenge->id, 'type' => $challenge->type],
            );
        }

        return $challenge->fresh(['creator', 'participants.user.streak:id,user_id,current,longest']);
    }

    /**
     * Accept a pending challenge invitation.
     * For duels, acceptance activates the challenge starting today (UTC).
     */
    public function acceptInvite(User $user, Challenge $challenge): Challenge
    {
        if (in_array($challenge->status, [Challenge::STATUS_COMPLETED, Challenge::STATUS_CANCELLED], true)) {
            throw ValidationException::withMessages([
                'challenge' => ['This challenge is no longer open for acceptance.'],
            ]);
        }

        $nowUtc = CarbonImmutable::now('UTC');
        $expired = false;

        $activated = DB::transaction(function () use ($user, $challenge, $nowUtc, &$expired): bool {
            $lockedChallenge = Challenge::query()
                ->where('id', $challenge->id)
                ->lockForUpdate()
                ->firstOrFail();

            $participant = ChallengeParticipant::query()
                ->where('challenge_id', $lockedChallenge->id)
                ->where('user_id', $user->id)
                ->lockForUpdate()
                ->first();

            if ($participant === null) {
                throw ValidationException::withMessages([
                    'challenge' => ['You do not have an invitation to this challenge.'],
                ]);
            }

            if ($participant->status === ChallengeParticipant::STATUS_ACCEPTED) {
                return false;
            }

            if ($participant->status !== ChallengeParticipant::STATUS_INVITED) {
                throw ValidationException::withMessages([
                    'challenge' => ['This invitation is no longer pending.'],
                ]);
            }

            if ($participant->isInviteExpired()) {
                $participant->update(['status' => ChallengeParticipant::STATUS_DECLINED]);
                if ($lockedChallenge->type === Challenge::TYPE_DUEL && $lockedChallenge->status === Challenge::STATUS_PENDING) {
                    $lockedChallenge->update(['status' => Challenge::STATUS_CANCELLED]);
                }
                $expired = true;

                return false;
            }

            $participant->update([
                'status' => ChallengeParticipant::STATUS_ACCEPTED,
                'joined_at' => $nowUtc,
            ]);

            $becameActive = false;

            // Duel starts immediately when the invitee accepts.
            if ($lockedChallenge->type === Challenge::TYPE_DUEL && $lockedChallenge->status === Challenge::STATUS_PENDING) {
                $startDate = $nowUtc->toDateString();
                $endDate = $nowUtc->addDays($lockedChallenge->duration_days - 1)->toDateString();
                $lockedChallenge->update([
                    'status' => Challenge::STATUS_ACTIVE,
                    'start_date' => $startDate,
                    'end_date' => $endDate,
                ]);
                $becameActive = true;
            } elseif (
                $lockedChallenge->type === Challenge::TYPE_GROUP
                && $lockedChallenge->status === Challenge::STATUS_PENDING
                && $lockedChallenge->start_date !== null
                && $lockedChallenge->start_date->toDateString() <= $nowUtc->toDateString()
            ) {
                $lockedChallenge->update(['status' => Challenge::STATUS_ACTIVE]);
                $becameActive = true;
            }

            // If active now, sync validated steps inside the active window for accepted members.
            if ($lockedChallenge->status === Challenge::STATUS_ACTIVE) {
                if ($becameActive) {
                    $acceptedParticipants = $lockedChallenge->acceptedParticipants()->with('user')->get();
                    foreach ($acceptedParticipants as $accepted) {
                        if ($accepted->user !== null) {
                            $this->recalculateParticipantStepsInTransaction($accepted->user, $lockedChallenge);
                        }
                    }
                } else {
                    $this->recalculateParticipantStepsInTransaction($user, $lockedChallenge);
                }
            }

            return true;
        });

        if ($expired) {
            throw ValidationException::withMessages([
                'challenge' => ['This challenge invitation has expired.'],
            ]);
        }

        $fresh = $challenge->fresh(['creator', 'participants.user.streak:id,user_id,current,longest']);

        if ($activated) {
            if ($fresh->creator !== null && $fresh->creator_id !== $user->id) {
                $this->notifications->send(
                    recipient: $fresh->creator,
                    type: AppNotification::TYPE_CHALLENGE_ACCEPTED,
                    title: 'Challenge accepted',
                    body: "{$user->name} accepted your invitation to \"{$fresh->name}\".",
                    actor: $user,
                    data: ['challenge_id' => $fresh->id],
                );
            }

            if ($fresh->status === Challenge::STATUS_ACTIVE) {
                $this->forgetHomeCache($fresh->participants->pluck('user_id')->all());
                $this->broadcastStandings($fresh);
            }
        }

        return $fresh;
    }

    /**
     * Decline a challenge invitation. Declining a pending duel cancels the duel.
     */
    public function declineInvite(User $user, Challenge $challenge): Challenge
    {
        DB::transaction(function () use ($user, $challenge): void {
            $lockedChallenge = Challenge::query()
                ->where('id', $challenge->id)
                ->lockForUpdate()
                ->firstOrFail();

            $participant = ChallengeParticipant::query()
                ->where('challenge_id', $lockedChallenge->id)
                ->where('user_id', $user->id)
                ->lockForUpdate()
                ->first();

            if ($participant === null || $participant->user_id === $lockedChallenge->creator_id) {
                throw ValidationException::withMessages([
                    'challenge' => ['You cannot decline this challenge.'],
                ]);
            }

            if ($participant->status !== ChallengeParticipant::STATUS_INVITED) {
                throw ValidationException::withMessages([
                    'challenge' => ['This invitation can no longer be declined.'],
                ]);
            }

            $participant->update(['status' => ChallengeParticipant::STATUS_DECLINED]);

            if ($lockedChallenge->type === Challenge::TYPE_DUEL && $lockedChallenge->status === Challenge::STATUS_PENDING) {
                $lockedChallenge->update(['status' => Challenge::STATUS_CANCELLED]);
            }
        });

        return $challenge->fresh(['creator', 'participants.user.streak:id,user_id,current,longest']);
    }

    /**
     * Cancel a challenge (creator only, before it starts OR if no one else has accepted).
     */
    public function cancelChallenge(User $creator, Challenge $challenge): Challenge
    {
        DB::transaction(function () use ($creator, $challenge): void {
            $locked = Challenge::query()
                ->where('id', $challenge->id)
                ->lockForUpdate()
                ->firstOrFail();

            if (in_array($locked->status, [Challenge::STATUS_COMPLETED, Challenge::STATUS_CANCELLED], true)) {
                throw ValidationException::withMessages([
                    'challenge' => ['This challenge can no longer be cancelled.'],
                ]);
            }

            $otherAcceptedExists = ChallengeParticipant::query()
                ->where('challenge_id', $locked->id)
                ->where('user_id', '!=', $creator->id)
                ->where('status', ChallengeParticipant::STATUS_ACCEPTED)
                ->exists();

            $canCancel = $locked->status === Challenge::STATUS_PENDING || ! $otherAcceptedExists;

            if (! $canCancel) {
                throw ValidationException::withMessages([
                    'challenge' => ['An active challenge with accepted participants cannot be cancelled.'],
                ]);
            }

            $locked->update(['status' => Challenge::STATUS_CANCELLED]);
        });

        $this->forgetHomeCache($challenge->participants()->pluck('user_id')->all());

        return $challenge->fresh(['creator', 'participants.user.streak:id,user_id,current,longest']);
    }

    /**
     * Called from UpdateChallengesOnStepsSynced when validated competition steps sync.
     * Updates challenge_daily_steps and total_steps transactionally and broadcasts standings.
     */
    public function syncUserFromSteps(User $user, string $date): void
    {
        $todayUtc = CarbonImmutable::now('UTC')->toDateString();

        // Lazily activate any pending group challenge for this user whose start_date has arrived.
        $dueGroupIds = Challenge::query()
            ->where('type', Challenge::TYPE_GROUP)
            ->where('status', Challenge::STATUS_PENDING)
            ->whereNotNull('start_date')
            ->whereDate('start_date', '<=', $todayUtc)
            ->whereHas('participants', fn ($q) => $q
                ->where('user_id', $user->id)
                ->where('status', ChallengeParticipant::STATUS_ACCEPTED))
            ->pluck('id');

        foreach ($dueGroupIds as $dueId) {
            $this->activatePendingGroupChallenge($dueId);
        }

        $activeChallenges = Challenge::query()
            ->where('status', Challenge::STATUS_ACTIVE)
            ->whereNotNull('start_date')
            ->whereNotNull('end_date')
            ->whereDate('start_date', '<=', $date)
            ->whereDate('end_date', '>=', $date)
            ->whereHas('participants', fn ($q) => $q
                ->where('user_id', $user->id)
                ->where('status', ChallengeParticipant::STATUS_ACCEPTED))
            ->get();

        foreach ($activeChallenges as $challenge) {
            $updated = DB::transaction(function () use ($user, $challenge): bool {
                $participant = ChallengeParticipant::query()
                    ->where('challenge_id', $challenge->id)
                    ->where('user_id', $user->id)
                    ->where('status', ChallengeParticipant::STATUS_ACCEPTED)
                    ->lockForUpdate()
                    ->first();

                if ($participant === null) {
                    return false;
                }

                $this->recalculateParticipantStepsInTransaction($user, $challenge);

                return true;
            });

            if ($updated) {
                $this->forgetHomeCache([$user->id]);
                $this->broadcastStandings($challenge->fresh());
            }
        }
    }

    /**
     * Refresh a single accepted participant's validated steps within the active window.
     */
    public function refreshParticipant(User $user, Challenge $challenge): ChallengeParticipant
    {
        return DB::transaction(fn (): ChallengeParticipant => $this->recalculateParticipantStepsInTransaction($user, $challenge));
    }

    /**
     * Hourly idempotent lifecycle processor:
     *  1. Activates pending group challenges whose start_date <= today (UTC)
     *  2. Expires invitations older than 48 hours (and cancels pending duels with expired invites)
     *  3. Completes active challenges whose end_date < today (UTC), determining winner/tie,
     *     firing ChallengeWon, and queueing notifications to all accepted participants
     *
     * @return array{activated: int, expired_invites: int, completed: int}
     */
    public function processLifecycle(?CarbonImmutable $at = null): array
    {
        $nowUtc = ($at ?? CarbonImmutable::now('UTC'))->utc();

        $activated = $this->activateDueGroupChallenges($nowUtc);
        $expired = $this->expireStaleInvites($nowUtc);
        $completed = $this->closeFinished($nowUtc);

        return [
            'activated' => $activated,
            'expired_invites' => $expired,
            'completed' => $completed,
        ];
    }

    /**
     * Complete finished active challenges idempotently inside a transaction.
     */
    public function closeFinished(?CarbonImmutable $at = null): int
    {
        $todayUtc = ($at ?? CarbonImmutable::now('UTC'))->utc()->toDateString();
        $closedCount = 0;

        Challenge::query()
            ->where('status', Challenge::STATUS_ACTIVE)
            ->whereNotNull('end_date')
            ->whereDate('end_date', '<', $todayUtc)
            ->orderBy('id')
            ->chunkById(50, function (Collection $challenges) use (&$closedCount): void {
                foreach ($challenges as $challenge) {
                    if ($this->completeChallenge($challenge)) {
                        $closedCount++;
                    }
                }
            });

        return $closedCount;
    }

    /**
     * Build the full detail payload for GET /challenges/{id} (including today's steps,
     * day-by-day breakdown, leader_id, and time_left_seconds).
     *
     * @return array<string, mixed>
     */
    public function buildDetailPayload(Challenge $challenge, User $viewer): array
    {
        $challenge->load([
            'creator.streak:id,user_id,current,longest',
            'participants.user.streak:id,user_id,current,longest',
        ]);

        $todayUtc = CarbonImmutable::now('UTC')->toDateString();

        $dailyRows = ChallengeDailyStep::query()
            ->where('challenge_id', $challenge->id)
            ->orderBy('date')
            ->get();

        $todayStepsByUser = $dailyRows
            ->filter(fn (ChallengeDailyStep $row): bool => $row->date->toDateString() === $todayUtc)
            ->pluck('steps', 'user_id');

        $sortedParticipants = $challenge->participants
            ->sort(function (ChallengeParticipant $a, ChallengeParticipant $b): int {
                $aAccepted = $a->status === ChallengeParticipant::STATUS_ACCEPTED ? 0 : 1;
                $bAccepted = $b->status === ChallengeParticipant::STATUS_ACCEPTED ? 0 : 1;
                if ($aAccepted !== $bAccepted) {
                    return $aAccepted <=> $bAccepted;
                }
                if ($a->total_steps !== $b->total_steps) {
                    return $b->total_steps <=> $a->total_steps;
                }

                return $a->id <=> $b->id;
            })
            ->values();

        $acceptedSorted = $sortedParticipants
            ->where('status', ChallengeParticipant::STATUS_ACCEPTED)
            ->values();

        $leaderId = null;
        if ($acceptedSorted->isNotEmpty()) {
            $topSteps = $acceptedSorted->first()->total_steps;
            $topCount = $acceptedSorted->where('total_steps', $topSteps)->count();
            $leaderId = $topCount === 1 ? $acceptedSorted->first()->user_id : null;
        }

        $rank = 0;
        $participantsPayload = $sortedParticipants->map(function (ChallengeParticipant $p) use (
            $todayStepsByUser,
            $viewer,
            &$rank,
        ): array {
            $isAccepted = $p->status === ChallengeParticipant::STATUS_ACCEPTED;
            if ($isAccepted) {
                $rank++;
            }

            return [
                'user_id' => $p->user_id,
                'status' => $p->status,
                'rank' => $isAccepted ? $rank : null,
                'total_steps' => (int) $p->total_steps,
                'today_steps' => (int) ($todayStepsByUser->get($p->user_id) ?? 0),
                'joined_at' => $p->joined_at?->utc()->toIso8601ZuluString(),
                'is_me' => $p->user_id === $viewer->id,
                'user' => $p->user !== null ? [
                    'id' => $p->user->id,
                    'name' => $p->user->name,
                    'username' => $p->user->username,
                    'avatar_url' => $p->user->resolvedAvatarUrl(),
                    'streak' => [
                        'current' => (int) ($p->user->streak?->current ?? 0),
                        'longest' => (int) ($p->user->streak?->longest ?? 0),
                    ],
                ] : [
                    'id' => null,
                    'name' => 'Deleted user',
                    'username' => null,
                    'avatar_url' => null,
                    'streak' => ['current' => 0, 'longest' => 0],
                ],
            ];
        })->all();

        // Build day-by-day chart breakdown across the challenge window.
        $daysBreakdown = [];
        if ($challenge->start_date !== null && $challenge->end_date !== null) {
            $groupedByDate = $dailyRows->groupBy(fn (ChallengeDailyStep $r): string => $r->date->toDateString());
            $cursor = CarbonImmutable::parse($challenge->start_date->toDateString(), 'UTC');
            $end = CarbonImmutable::parse($challenge->end_date->toDateString(), 'UTC');
            $acceptedIds = $acceptedSorted->pluck('user_id')->filter()->values()->all();

            while ($cursor->lte($end)) {
                $dateStr = $cursor->toDateString();
                $dayEntries = ($groupedByDate->get($dateStr) ?? collect())->pluck('steps', 'user_id');

                $daysBreakdown[] = [
                    'date' => $dateStr,
                    'participants' => array_map(
                        fn (int $uid): array => [
                            'user_id' => $uid,
                            'steps' => (int) ($dayEntries->get($uid) ?? 0),
                        ],
                        $acceptedIds,
                    ),
                ];

                $cursor = $cursor->addDay();
            }
        }

        return [
            'challenge' => $challenge,
            'leader_id' => $leaderId,
            'time_left_seconds' => $challenge->timeLeftSeconds(),
            'participants' => $participantsPayload,
            'days_breakdown' => $daysBreakdown,
        ];
    }

    /**
     * Compact active challenge summary for GET /home.
     *
     * @return array<string, mixed>|null
     */
    public function activeSummaryForUser(User $user): ?array
    {
        $challenge = Challenge::query()
            ->where('status', Challenge::STATUS_ACTIVE)
            ->whereHas('participants', fn ($q) => $q
                ->where('user_id', $user->id)
                ->where('status', ChallengeParticipant::STATUS_ACCEPTED))
            ->with(['participants' => fn ($q) => $q
                ->where('status', ChallengeParticipant::STATUS_ACCEPTED)
                ->with('user:id,name,username,avatar_url,avatar_path')
                ->orderByDesc('total_steps')
                ->orderBy('id')])
            ->orderBy('end_date')
            ->orderByDesc('id')
            ->first();

        if ($challenge === null) {
            return null;
        }

        $accepted = $challenge->participants->values();
        $myRank = null;
        $mySteps = 0;

        foreach ($accepted as $idx => $participant) {
            if ($participant->user_id === $user->id) {
                $myRank = $idx + 1;
                $mySteps = (int) $participant->total_steps;
                break;
            }
        }

        $leader = $accepted->first();
        $topCount = $leader !== null
            ? $accepted->where('total_steps', $leader->total_steps)->count()
            : 0;

        $opponent = $challenge->type === Challenge::TYPE_DUEL
            ? $accepted->first(fn (ChallengeParticipant $p): bool => $p->user_id !== $user->id)
            : null;

        return [
            'id' => $challenge->id,
            'name' => $challenge->name,
            'type' => $challenge->type,
            'status' => $challenge->status,
            'duration_days' => $challenge->duration_days,
            'start_date' => $challenge->start_date?->toDateString(),
            'end_date' => $challenge->end_date?->toDateString(),
            'time_left_seconds' => $challenge->timeLeftSeconds(),
            'participants_count' => $accepted->count(),
            'my_steps' => $mySteps,
            'my_rank' => $myRank,
            'leader_id' => $topCount === 1 ? $leader?->user_id : null,
            'leader_steps' => (int) ($leader?->total_steps ?? 0),
            'opponent' => $opponent !== null && $opponent->user !== null ? [
                'id' => $opponent->user->id,
                'name' => $opponent->user->name,
                'username' => $opponent->user->username,
                'avatar_url' => $opponent->user->resolvedAvatarUrl(),
                'total_steps' => (int) $opponent->total_steps,
            ] : null,
        ];
    }

    /**
     * Validate friend eligibility (accepted follow, not self, not blocked) and
     * participant count constraints (duel = 2, group <= 10).
     *
     * @param  list<int>  $friendIds
     */
    private function assertValidFriendList(
        User $creator,
        array $friendIds,
        string $type,
        int $currentNonDeclinedCount,
    ): void {
        if (in_array($creator->id, $friendIds, true)) {
            throw ValidationException::withMessages([
                'friend_ids' => ['You cannot invite yourself to a challenge.'],
            ]);
        }

        $resultingTotal = $currentNonDeclinedCount + count($friendIds);

        if ($type === Challenge::TYPE_DUEL && $resultingTotal !== Challenge::DUEL_PARTICIPANTS) {
            throw ValidationException::withMessages([
                'friend_ids' => ['A duel challenge must have exactly 2 participants (you and 1 friend).'],
            ]);
        }

        if ($type === Challenge::TYPE_GROUP && $resultingTotal > Challenge::MAX_PARTICIPANTS) {
            throw ValidationException::withMessages([
                'friend_ids' => ['A group challenge can have at most 10 participants.'],
            ]);
        }

        if ($friendIds === []) {
            return;
        }

        $blockedIds = $this->blockService->blockedUserIdsFor($creator);
        if (array_intersect($friendIds, $blockedIds) !== []) {
            throw ValidationException::withMessages([
                'friend_ids' => ['You cannot invite blocked users to a challenge.'],
            ]);
        }

        // Only mutual or followed friends (accepted follow from creator -> friend).
        $followedFriendIds = Follow::query()
            ->where('follower_id', $creator->id)
            ->whereIn('following_id', $friendIds)
            ->where('status', Follow::STATUS_ACCEPTED)
            ->pluck('following_id')
            ->map(fn ($id): int => (int) $id)
            ->all();

        $notFollowed = array_values(array_diff($friendIds, $followedFriendIds));
        if ($notFollowed !== []) {
            throw ValidationException::withMessages([
                'friend_ids' => ['You can only invite friends you follow.'],
            ]);
        }
    }

    private function recalculateParticipantStepsInTransaction(User $user, Challenge $challenge): ChallengeParticipant
    {
        $participant = ChallengeParticipant::query()
            ->where('challenge_id', $challenge->id)
            ->where('user_id', $user->id)
            ->where('status', ChallengeParticipant::STATUS_ACCEPTED)
            ->firstOrFail();

        if ($challenge->start_date === null || $challenge->end_date === null) {
            return $participant;
        }

        $validatedDays = DailyStep::query()
            ->where('user_id', $user->id)
            ->whereBetween('date', [$challenge->start_date->toDateString(), $challenge->end_date->toDateString()])
            ->where('is_validated', true)
            ->where('is_manual', false)
            ->where(function ($q): void {
                $q->whereIn('validation_status', [DailyStep::VALIDATION_CLEAN, 'approved'])
                    ->orWhereNull('validation_status');
            })
            ->get(['date', 'steps']);

        $validDates = [];
        $total = 0;

        foreach ($validatedDays as $day) {
            $dateStr = $day->date->toDateString();
            $steps = max(0, (int) $day->steps);
            $validDates[] = $dateStr;
            $total += $steps;

            ChallengeDailyStep::updateOrCreate(
                [
                    'challenge_id' => $challenge->id,
                    'user_id' => $user->id,
                    'date' => $dateStr,
                ],
                [
                    'steps' => $steps,
                ],
            );
        }

        // Remove any previously recorded day that is no longer validated.
        ChallengeDailyStep::query()
            ->where('challenge_id', $challenge->id)
            ->where('user_id', $user->id)
            ->when($validDates !== [], fn ($q) => $q->whereNotIn('date', $validDates))
            ->delete();

        $participant->update(['total_steps' => $total]);

        return $participant->fresh();
    }

    private function activateDueGroupChallenges(CarbonImmutable $nowUtc): int
    {
        $todayUtc = $nowUtc->toDateString();
        $activated = 0;

        Challenge::query()
            ->where('type', Challenge::TYPE_GROUP)
            ->where('status', Challenge::STATUS_PENDING)
            ->whereNotNull('start_date')
            ->whereDate('start_date', '<=', $todayUtc)
            ->orderBy('id')
            ->chunkById(100, function (Collection $challenges) use (&$activated): void {
                foreach ($challenges as $challenge) {
                    if ($this->activatePendingGroupChallenge((int) $challenge->id)) {
                        $activated++;
                    }
                }
            });

        return $activated;
    }

    private function activatePendingGroupChallenge(int $challengeId): bool
    {
        return DB::transaction(function () use ($challengeId): bool {
            $locked = Challenge::query()
                ->where('id', $challengeId)
                ->lockForUpdate()
                ->first();

            if ($locked === null || $locked->status !== Challenge::STATUS_PENDING) {
                return false;
            }

            $locked->update(['status' => Challenge::STATUS_ACTIVE]);

            $accepted = $locked->acceptedParticipants()->with('user')->get();
            foreach ($accepted as $participant) {
                if ($participant->user !== null) {
                    $this->recalculateParticipantStepsInTransaction($participant->user, $locked);
                }
            }

            return true;
        });
    }

    private function expireStaleInvites(CarbonImmutable $nowUtc): int
    {
        $cutoff = $nowUtc->subHours(Challenge::INVITE_EXPIRY_HOURS);
        $expiredCount = 0;

        ChallengeParticipant::query()
            ->where('status', ChallengeParticipant::STATUS_INVITED)
            ->where(function ($q) use ($cutoff): void {
                $q->where('invited_at', '<=', $cutoff)
                    ->orWhere(function ($sub) use ($cutoff): void {
                        $sub->whereNull('invited_at')->where('created_at', '<=', $cutoff);
                    });
            })
            ->orderBy('id')
            ->chunkById(100, function (Collection $staleParticipants) use (&$expiredCount): void {
                foreach ($staleParticipants as $stale) {
                    DB::transaction(function () use ($stale, &$expiredCount): void {
                        $lockedParticipant = ChallengeParticipant::query()
                            ->where('id', $stale->id)
                            ->lockForUpdate()
                            ->first();

                        if ($lockedParticipant === null || $lockedParticipant->status !== ChallengeParticipant::STATUS_INVITED) {
                            return;
                        }

                        $lockedParticipant->update(['status' => ChallengeParticipant::STATUS_DECLINED]);
                        $expiredCount++;

                        $challenge = Challenge::query()
                            ->where('id', $lockedParticipant->challenge_id)
                            ->lockForUpdate()
                            ->first();

                        if (
                            $challenge !== null
                            && $challenge->type === Challenge::TYPE_DUEL
                            && $challenge->status === Challenge::STATUS_PENDING
                        ) {
                            $challenge->update(['status' => Challenge::STATUS_CANCELLED]);
                        }
                    });
                }
            });

        return $expiredCount;
    }

    private function completeChallenge(Challenge $challenge): bool
    {
        $winnerUser = null;
        $notificationsToSend = [];
        $completedChallenge = null;

        $didComplete = DB::transaction(function () use (
            $challenge,
            &$winnerUser,
            &$notificationsToSend,
            &$completedChallenge,
        ): bool {
            $locked = Challenge::query()
                ->where('id', $challenge->id)
                ->lockForUpdate()
                ->first();

            if ($locked === null || $locked->status !== Challenge::STATUS_ACTIVE) {
                return false;
            }

            $accepted = $locked->acceptedParticipants()
                ->with('user')
                ->lockForUpdate()
                ->get();

            foreach ($accepted as $participant) {
                if ($participant->user !== null) {
                    $this->recalculateParticipantStepsInTransaction($participant->user, $locked);
                }
            }

            $accepted = $locked->acceptedParticipants()
                ->with('user.notificationSetting')
                ->orderByDesc('total_steps')
                ->orderBy('id')
                ->get();

            $winnerId = null;
            $isTie = false;

            if ($accepted->isNotEmpty()) {
                $topSteps = (int) $accepted->max('total_steps');
                $topParticipants = $accepted->where('total_steps', $topSteps)->values();

                if ($topParticipants->count() > 1) {
                    $isTie = true;
                    $winnerId = null;
                } else {
                    $winnerParticipant = $topParticipants->first();
                    $winnerId = $winnerParticipant->user_id;
                    $winnerUser = $winnerParticipant->user;
                }
            }

            $locked->update([
                'status' => Challenge::STATUS_COMPLETED,
                'winner_id' => $winnerId,
                'is_tie' => $isTie,
            ]);

            $completedChallenge = $locked->fresh();

            foreach ($accepted as $participant) {
                if ($participant->user === null) {
                    continue;
                }

                if ($isTie) {
                    $body = "It's a tie in \"{$locked->name}\"!";
                } elseif ($participant->user_id === $winnerId) {
                    $body = "You won \"{$locked->name}\" with ".number_format((int) $participant->total_steps).' steps!';
                } else {
                    $winnerName = $winnerUser?->name ?? 'Another walker';
                    $body = "\"{$locked->name}\" finished — {$winnerName} took #1!";
                }

                $notificationsToSend[] = [
                    'user' => $participant->user,
                    'body' => $body,
                ];
            }

            return true;
        });

        if (! $didComplete || $completedChallenge === null) {
            return false;
        }

        if ($winnerUser !== null && ! $completedChallenge->is_tie) {
            event(new ChallengeWon($completedChallenge, $winnerUser));
        }

        foreach ($notificationsToSend as $item) {
            $this->notifications->send(
                recipient: $item['user'],
                type: AppNotification::TYPE_CHALLENGE_COMPLETED,
                title: 'Challenge complete',
                body: $item['body'],
                actor: $winnerUser,
                data: [
                    'challenge_id' => $completedChallenge->id,
                    'winner_id' => $completedChallenge->winner_id,
                    'is_tie' => $completedChallenge->is_tie ? '1' : '0',
                ],
            );
        }

        $this->forgetHomeCache($completedChallenge->participants()->pluck('user_id')->all());

        return true;
    }

    /**
     * @param  list<int>  $userIds
     */
    private function forgetHomeCache(array $userIds): void
    {
        foreach (array_unique($userIds) as $userId) {
            Cache::forget("home:summary:user:{$userId}");
        }
    }

    private function broadcastStandings(Challenge $challenge): void
    {
        $todayUtc = CarbonImmutable::now('UTC')->toDateString();

        $accepted = $challenge->acceptedParticipants()
            ->orderByDesc('total_steps')
            ->orderBy('id')
            ->get();

        $todayMap = ChallengeDailyStep::query()
            ->where('challenge_id', $challenge->id)
            ->whereDate('date', $todayUtc)
            ->pluck('steps', 'user_id');

        $topSteps = $accepted->first()?->total_steps;
        $topCount = $topSteps !== null ? $accepted->where('total_steps', $topSteps)->count() : 0;
        $leaderId = $topCount === 1 ? $accepted->first()?->user_id : null;

        $standings = $accepted->values()->map(fn (ChallengeParticipant $p, int $idx): array => [
            'user_id' => $p->user_id,
            'total_steps' => (int) $p->total_steps,
            'today_steps' => (int) ($todayMap->get($p->user_id) ?? 0),
            'rank' => $idx + 1,
        ])->all();

        event(new ChallengeStandingsUpdated(
            challengeId: $challenge->id,
            leaderId: $leaderId,
            standings: $standings,
        ));
    }
}
