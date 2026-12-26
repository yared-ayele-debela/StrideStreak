<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\InviteChallengeFriendsRequest;
use App\Http\Requests\Api\V1\StoreChallengeRequest;
use App\Http\Resources\ChallengeDetailResource;
use App\Http\Resources\ChallengeResource;
use App\Models\Challenge;
use App\Models\ChallengeParticipant;
use App\Services\ChallengeService;
use App\Support\ApiResponse;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class ChallengeController extends Controller
{
    public function __construct(
        private readonly ChallengeService $challengeService,
    ) {}

    /**
     * GET /api/v1/challenges?status=active|invites|past
     */
    public function index(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'status' => ['sometimes', 'string', 'in:active,invites,past'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        $userId = $request->user()->id;
        $statusFilter = $validated['status'] ?? null;
        $perPage = (int) ($validated['per_page'] ?? 20);
        $inviteCutoff = CarbonImmutable::now('UTC')->subHours(Challenge::INVITE_EXPIRY_HOURS);

        $query = Challenge::query()
            ->with(['creator', 'participants'])
            ->orderByDesc('id');

        if ($statusFilter === 'active') {
            $query->whereIn('status', [Challenge::STATUS_ACTIVE, Challenge::STATUS_PENDING])
                ->whereHas('participants', fn ($q) => $q
                    ->where('user_id', $userId)
                    ->where('status', ChallengeParticipant::STATUS_ACCEPTED));
        } elseif ($statusFilter === 'invites') {
            $query->whereIn('status', [Challenge::STATUS_PENDING, Challenge::STATUS_ACTIVE])
                ->whereHas('participants', fn ($q) => $q
                    ->where('user_id', $userId)
                    ->where('status', ChallengeParticipant::STATUS_INVITED)
                    ->where(function ($sub) use ($inviteCutoff): void {
                        $sub->where('invited_at', '>', $inviteCutoff)
                            ->orWhere(function ($fallback) use ($inviteCutoff): void {
                                $fallback->whereNull('invited_at')->where('created_at', '>', $inviteCutoff);
                            });
                    }));
        } elseif ($statusFilter === 'past') {
            $query->whereIn('status', [Challenge::STATUS_COMPLETED, Challenge::STATUS_CANCELLED])
                ->whereHas('participants', fn ($q) => $q
                    ->where('user_id', $userId)
                    ->whereIn('status', [
                        ChallengeParticipant::STATUS_ACCEPTED,
                        ChallengeParticipant::STATUS_INVITED,
                    ]));
        } else {
            $query->whereHas('participants', fn ($q) => $q
                ->where('user_id', $userId)
                ->whereIn('status', [
                    ChallengeParticipant::STATUS_ACCEPTED,
                    ChallengeParticipant::STATUS_INVITED,
                ]));
        }

        $paginator = $query->cursorPaginate($perPage);

        return ApiResponse::cursorPaginated($paginator, ChallengeResource::class);
    }

    /**
     * POST /api/v1/challenges
     */
    public function store(StoreChallengeRequest $request): JsonResponse
    {
        $challenge = $this->challengeService->createChallenge(
            creator: $request->user(),
            data: $request->validated(),
        );

        return (new ChallengeResource($challenge))
            ->response()
            ->setStatusCode(201);
    }

    /**
     * GET /api/v1/challenges/{challenge}
     */
    public function show(Request $request, Challenge $challenge): ChallengeDetailResource
    {
        Gate::forUser($request->user())->authorize('view', $challenge);

        $detail = $this->challengeService->buildDetailPayload($challenge, $request->user());

        return new ChallengeDetailResource($detail);
    }

    /**
     * POST /api/v1/challenges/{challenge}/accept
     */
    public function accept(Request $request, Challenge $challenge): ChallengeResource
    {
        Gate::forUser($request->user())->authorize('view', $challenge);

        $updated = $this->challengeService->acceptInvite($request->user(), $challenge);

        return new ChallengeResource($updated);
    }

    /**
     * POST /api/v1/challenges/{challenge}/decline
     */
    public function decline(Request $request, Challenge $challenge): ChallengeResource
    {
        Gate::forUser($request->user())->authorize('view', $challenge);

        $updated = $this->challengeService->declineInvite($request->user(), $challenge);

        return new ChallengeResource($updated);
    }

    /**
     * Legacy alias: POST /api/v1/challenges/{challenge}/respond
     */
    public function respond(Request $request, Challenge $challenge): ChallengeResource
    {
        Gate::forUser($request->user())->authorize('view', $challenge);

        $data = $request->validate([
            'status' => ['required', 'in:accepted,declined'],
        ]);

        $updated = $data['status'] === ChallengeParticipant::STATUS_ACCEPTED
            ? $this->challengeService->acceptInvite($request->user(), $challenge)
            : $this->challengeService->declineInvite($request->user(), $challenge);

        return new ChallengeResource($updated);
    }

    /**
     * POST /api/v1/challenges/{challenge}/cancel
     */
    public function cancel(Request $request, Challenge $challenge): ChallengeResource
    {
        Gate::forUser($request->user())->authorize('cancel', $challenge);

        $cancelled = $this->challengeService->cancelChallenge($request->user(), $challenge);

        return new ChallengeResource($cancelled);
    }

    /**
     * POST /api/v1/challenges/{challenge}/invite
     */
    public function invite(InviteChallengeFriendsRequest $request, Challenge $challenge): ChallengeResource
    {
        Gate::forUser($request->user())->authorize('invite', $challenge);

        $updated = $this->challengeService->inviteFriends(
            creator: $request->user(),
            challenge: $challenge,
            friendIds: $request->validated('friend_ids'),
        );

        return new ChallengeResource($updated);
    }

    /**
     * GET /api/v1/challenges/{challenge}/share
     */
    public function share(Request $request, Challenge $challenge): JsonResponse
    {
        Gate::forUser($request->user())->authorize('view', $challenge);

        return response()->json([
            'data' => [
                'challenge_id' => $challenge->id,
                'code' => $challenge->share_code,
                'share_url' => $challenge->shareUrl(),
                'deep_link' => $challenge->deepLink(),
            ],
        ]);
    }
}
