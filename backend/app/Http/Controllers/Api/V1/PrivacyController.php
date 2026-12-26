<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\UpdatePrivacyRequest;
use App\Http\Resources\UserResource;
use App\Services\FollowService;
use Illuminate\Http\JsonResponse;

class PrivacyController extends Controller
{
    public function update(
        UpdatePrivacyRequest $request,
        FollowService $followService,
    ): JsonResponse {
        $result = $followService->updatePrivacy(
            $request->user(),
            (bool) $request->validated('is_private'),
        );

        return response()->json([
            'data' => new UserResource($result['user']),
            'meta' => [
                'auto_accepted_requests' => $result['auto_accepted_count'],
            ],
        ]);
    }
}
