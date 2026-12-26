<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Profile\CompleteOnboardingAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\CompleteOnboardingRequest;
use App\Http\Requests\Api\V1\UpdateMeRequest;
use App\Http\Requests\Api\V1\UploadAvatarRequest;
use App\Http\Resources\UserResource;
use App\Services\AvatarService;
use Illuminate\Http\Request;

class MeController extends Controller
{
    public function show(Request $request): UserResource
    {
        return new UserResource($request->user());
    }

    public function update(UpdateMeRequest $request): UserResource
    {
        $user = $request->user();
        $user->update($request->validated());

        return new UserResource($user->fresh());
    }

    public function uploadAvatar(
        UploadAvatarRequest $request,
        AvatarService $avatarService,
    ): UserResource {
        $user = $avatarService->upload(
            $request->user(),
            $request->file('avatar'),
        );

        return new UserResource($user);
    }

    public function completeOnboarding(
        CompleteOnboardingRequest $request,
        CompleteOnboardingAction $action,
    ): UserResource {
        $user = $action->execute($request->user(), $request->validated());

        return new UserResource($user);
    }
}
