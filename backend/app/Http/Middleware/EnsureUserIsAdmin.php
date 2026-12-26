<?php

namespace App\Http\Middleware;

use App\Support\ApiResponse;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Restricts admin routes to authenticated users with is_admin = true.
 */
class EnsureUserIsAdmin
{
    public function handle(Request $request, Closure $next): Response
    {
        if (! $request->user() || ! $request->user()->is_admin) {
            return ApiResponse::error(
                message: 'Administrator access required.',
                code: 'FORBIDDEN',
                status: 403,
            );
        }

        return $next($request);
    }
}
