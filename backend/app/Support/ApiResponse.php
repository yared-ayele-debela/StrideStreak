<?php

namespace App\Support;

use Illuminate\Contracts\Pagination\CursorPaginator;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Shared JSON response helpers enforcing StrideStreak's API contract:
 *  - Error envelope: { "message": string, "code": string, "errors": { field: [msgs] } }
 *  - Cursor pagination envelope: { "data": [...], "meta": { "next_cursor": ?string, "has_more": bool } }
 */
final class ApiResponse
{
    /**
     * Build a consistent API error JSON response.
     *
     * @param  array<string, list<string>>  $errors
     */
    public static function error(
        string $message,
        string $code,
        int $status,
        array $errors = [],
        array $headers = [],
    ): JsonResponse {
        return response()->json([
            'message' => $message,
            'code' => $code,
            'errors' => (object) $errors,
        ], $status, $headers);
    }

    /**
     * Build a cursor-paginated JSON response for list endpoints.
     *
     * @param  class-string<JsonResource>  $resourceClass
     */
    public static function cursorPaginated(
        CursorPaginator $paginator,
        string $resourceClass,
    ): JsonResponse {
        $items = $resourceClass::collection($paginator->items())->resolve();
        $nextCursor = $paginator->nextCursor()?->encode();

        return response()->json([
            'data' => $items,
            'meta' => [
                'next_cursor' => $nextCursor,
                'has_more' => $paginator->hasMorePages(),
            ],
        ]);
    }
}
