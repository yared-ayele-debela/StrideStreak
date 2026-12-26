<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\NotificationSettingResource;
use App\Models\NotificationSetting;
use Illuminate\Http\Request;

class NotificationSettingController extends Controller
{
    public function show(Request $request): \Illuminate\Http\JsonResponse
    {
        $setting = NotificationSetting::forUser($request->user());

        return (new NotificationSettingResource($setting))
            ->response()
            ->setStatusCode(200);
    }

    public function update(Request $request): NotificationSettingResource
    {
        $validated = $request->validate([
            'streak_reminders' => ['sometimes', 'boolean'],
            'cheers' => ['sometimes', 'boolean'],
            'follows' => ['sometimes', 'boolean'],
            'challenges' => ['sometimes', 'boolean'],
            'leagues' => ['sometimes', 'boolean'],
            'likes_comments' => ['sometimes', 'boolean'],
            'reminder_time' => ['sometimes', 'string', 'regex:/^([01]\d|2[0-3]):[0-5]\d$/'],
        ]);

        $setting = NotificationSetting::forUser($request->user());
        $setting->update($validated);

        return new NotificationSettingResource($setting->fresh());
    }
}
