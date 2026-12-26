<?php

namespace App\Http\Controllers;

use App\Models\Challenge;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;

/**
 * Public share landing endpoint (`GET /c/{code}`) for WhatsApp/SMS links.
 * Returns minimal challenge metadata JSON with the app deep link (or redirects
 * directly to the deep link when `?redirect=1` is requested).
 */
class ChallengeShareLandingController extends Controller
{
    public function show(Request $request, string $code): JsonResponse|RedirectResponse
    {
        $challenge = Challenge::query()
            ->where('share_code', $code)
            ->with('creator:id,name,username')
            ->firstOrFail();

        if ($request->boolean('redirect')) {
            return redirect()->away($challenge->deepLink());
        }

        return response()->json([
            'data' => [
                'id' => $challenge->id,
                'code' => $challenge->share_code,
                'name' => $challenge->name,
                'type' => $challenge->type,
                'duration_days' => (int) $challenge->duration_days,
                'status' => $challenge->status,
                'deep_link' => $challenge->deepLink(),
                'creator' => $challenge->creator !== null ? [
                    'name' => $challenge->creator->name,
                    'username' => $challenge->creator->username,
                ] : null,
            ],
        ]);
    }
}
