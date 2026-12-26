<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\RegisterDeviceTokenRequest;
use App\Http\Resources\DeviceTokenResource;
use App\Models\DeviceToken;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;

class DeviceController extends Controller
{
    public function store(RegisterDeviceTokenRequest $request): JsonResponse
    {
        $data = $request->validated();

        $device = DeviceToken::updateOrCreate(
            ['token' => $data['token']],
            [
                'user_id' => $request->user()->id,
                'platform' => $data['platform'],
                'last_used_at' => now()->utc(),
            ],
        );

        return (new DeviceTokenResource($device))
            ->response()
            ->setStatusCode(201);
    }

    public function destroy(Request $request, string $token): Response
    {
        $device = DeviceToken::where('token', $token)->firstOrFail();

        Gate::forUser($request->user())->authorize('delete', $device);

        $device->delete();

        return response()->noContent();
    }
}
