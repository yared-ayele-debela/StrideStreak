<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Tracks authenticated users' last_seen_at timestamp (UTC), throttled to
 * avoid unnecessary write amplification on rapid sequential requests.
 */
class UpdateLastSeenAt
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if ($user !== null) {
            $shouldUpdate = $user->last_seen_at === null
                || $user->last_seen_at->lt(now()->subMinutes(2));

            if ($shouldUpdate) {
                $user->forceFill(['last_seen_at' => now()->utc()])->saveQuietly();
            }
        }

        return $next($request);
    }
}
