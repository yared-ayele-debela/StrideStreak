<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\CheckUsernameRequest;
use App\Services\UsernameAvailabilityService;
use Illuminate\Http\JsonResponse;

class UsernameController extends Controller
{
    public function check(
        CheckUsernameRequest $request,
        UsernameAvailabilityService $service,
    ): JsonResponse {
        $result = $service->check(
            rawUsername: (string) $request->validated('username'),
            ignoreUserId: $request->user('sanctum')?->id ?? $request->user()?->id,
        );

        return response()->json([
            'data' => $result,
        ]);
    }
}
