<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Cheer;
use App\Models\User;
use App\Services\CheerService;
use App\Support\UserLocalDate;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class CheerController extends Controller
{
    public function __construct(
        private readonly CheerService $cheerService,
    ) {}

    /**
     * POST /api/v1/users/{user}/cheers
     */
    public function store(Request $request, User $user): JsonResponse
    {
        $validated = $request->validate([
            'type' => ['required', 'string', Rule::in(Cheer::TYPES)],
            'post_id' => ['sometimes', 'nullable', 'integer', 'exists:posts,id'],
        ]);

        $cheer = $this->cheerService->sendCheer(
            sender: $request->user(),
            recipient: $user,
            type: $validated['type'],
            postId: isset($validated['post_id']) ? (int) $validated['post_id'] : null,
        );

        return response()->json([
            'data' => [
                'id' => $cheer->id,
                'from_user_id' => $cheer->from_user_id,
                'to_user_id' => $cheer->to_user_id,
                'post_id' => $cheer->post_id,
                'type' => $cheer->type,
                'streak_days' => $cheer->streak_days,
                'date' => $cheer->date->toDateString(),
                'created_at' => UserLocalDate::toIso8601Utc($cheer->created_at),
            ],
        ], 201);
    }

    /**
     * GET /api/v1/cheers/received (grouped by day & target, cursor paginated)
     */
    public function received(Request $request): JsonResponse
    {
        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));

        $paginator = Cheer::query()
            ->where('to_user_id', $request->user()->id)
            ->with('fromUser:id,name,username,avatar_url,avatar_path')
            ->orderByDesc('id')
            ->cursorPaginate($perPage);

        $grouped = collect($paginator->items())
            ->groupBy(fn (Cheer $c): string => $c->date->toDateString().'|'.$c->target_key)
            ->map(function ($group): array {
                /** @var Cheer $latest */
                $latest = $group->first();

                return [
                    'date' => $latest->date->toDateString(),
                    'target_key' => $latest->target_key,
                    'post_id' => $latest->post_id,
                    'streak_days' => $latest->streak_days,
                    'count' => $group->count(),
                    'unread_count' => $group->whereNull('read_at')->count(),
                    'latest_at' => UserLocalDate::toIso8601Utc($latest->created_at),
                    'cheers' => $group->map(fn (Cheer $c): array => [
                        'id' => $c->id,
                        'type' => $c->type,
                        'read' => $c->read_at !== null,
                        'from_user' => $c->fromUser !== null ? [
                            'id' => $c->fromUser->id,
                            'name' => $c->fromUser->name,
                            'username' => $c->fromUser->username,
                            'avatar_url' => $c->fromUser->resolvedAvatarUrl(),
                        ] : null,
                        'created_at' => UserLocalDate::toIso8601Utc($c->created_at),
                    ])->values()->all(),
                ];
            })
            ->values()
            ->all();

        return response()->json([
            'data' => $grouped,
            'meta' => [
                'next_cursor' => $paginator->nextCursor()?->encode(),
                'has_more' => $paginator->hasMorePages(),
            ],
        ]);
    }

    /**
     * GET /api/v1/cheers/unread-count
     */
    public function unreadCount(Request $request): JsonResponse
    {
        $count = Cheer::query()
            ->where('to_user_id', $request->user()->id)
            ->whereNull('read_at')
            ->count();

        return response()->json([
            'data' => [
                'unread_count' => $count,
            ],
        ]);
    }

    /**
     * POST /api/v1/cheers/mark-read
     */
    public function markRead(Request $request): JsonResponse
    {
        $updated = Cheer::query()
            ->where('to_user_id', $request->user()->id)
            ->whereNull('read_at')
            ->update(['read_at' => now()->utc()]);

        return response()->json([
            'data' => [
                'marked_read' => $updated,
                'unread_count' => 0,
            ],
        ]);
    }
}
