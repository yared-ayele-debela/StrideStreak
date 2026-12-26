<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\NotificationResource;
use App\Models\AppNotification;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class NotificationController extends Controller
{
    /**
     * GET /api/v1/notifications (cursor paginated, each item includes section: today|this_week|earlier)
     */
    public function index(Request $request): JsonResponse
    {
        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));

        $paginator = AppNotification::query()
            ->where('user_id', $request->user()->id)
            ->with('actor:id,name,username,avatar_url,avatar_path')
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->cursorPaginate($perPage);

        return ApiResponse::cursorPaginated($paginator, NotificationResource::class);
    }

    /**
     * POST /api/v1/notifications/{notification}/read
     */
    public function markRead(Request $request, AppNotification $notification): JsonResponse
    {
        if ($notification->user_id !== $request->user()->id) {
            abort(403, 'You may only update your own notifications.');
        }

        if ($notification->read_at === null) {
            $notification->update(['read_at' => now()->utc()]);
        }

        return response()->json([
            'data' => (new NotificationResource(
                $notification->fresh('actor:id,name,username,avatar_url,avatar_path')
            ))->resolve(),
        ]);
    }

    /**
     * POST /api/v1/notifications/read-all
     */
    public function readAll(Request $request): JsonResponse
    {
        $updated = AppNotification::query()
            ->where('user_id', $request->user()->id)
            ->whereNull('read_at')
            ->update(['read_at' => now()->utc()]);

        return response()->json([
            'data' => [
                'marked_read' => $updated,
                'unread_count' => 0,
            ],
        ]);
    }

    /**
     * DELETE /api/v1/notifications/{notification}
     */
    public function destroy(Request $request, AppNotification $notification): Response
    {
        if ($notification->user_id !== $request->user()->id) {
            abort(403, 'You may only delete your own notifications.');
        }

        $notification->delete();

        return response()->noContent();
    }

    /**
     * GET /api/v1/notifications/unread-count
     */
    public function unreadCount(Request $request): JsonResponse
    {
        $count = AppNotification::query()
            ->where('user_id', $request->user()->id)
            ->whereNull('read_at')
            ->count();

        return response()->json([
            'data' => [
                'unread_count' => $count,
            ],
        ]);
    }
}
