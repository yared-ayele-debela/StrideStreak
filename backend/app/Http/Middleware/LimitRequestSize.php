<?php

namespace App\Http\Middleware;

use App\Support\ApiResponse;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Rejects oversized API payloads early (12 MB for multipart uploads, 1 MB for JSON).
 */
class LimitRequestSize
{
    private const MAX_JSON_BYTES = 1_048_576; // 1 MB
    private const MAX_MULTIPART_BYTES = 12_582_912; // 12 MB

    public function handle(Request $request, Closure $next): Response
    {
        $contentLength = max(
            (int) $request->header('Content-Length', '0'),
            strlen((string) $request->getContent()),
        );
        $contentType = strtolower((string) $request->header('Content-Type', ''));
        $isMultipart = str_contains($contentType, 'multipart/form-data');

        $limit = $isMultipart ? self::MAX_MULTIPART_BYTES : self::MAX_JSON_BYTES;

        if ($contentLength > $limit) {
            return ApiResponse::error(
                message: 'Request payload exceeds the maximum allowed size.',
                code: 'PAYLOAD_TOO_LARGE',
                status: 413,
            );
        }

        return $next($request);
    }
}
