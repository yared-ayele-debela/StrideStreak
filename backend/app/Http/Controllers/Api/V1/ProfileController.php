<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\UpdateProfileRequest;
use App\Http\Resources\UserResource;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class ProfileController extends Controller
{
    public function show(Request $request)
    {
        return response()->json(['data' => new UserResource($request->user())]);
    }

    public function update(UpdateProfileRequest $request)
    {
        $request->user()->update($request->validated());
        return response()->json(['data' => new UserResource($request->user()->fresh())]);
    }

    public function avatar(Request $request)
    {
        $data = $request->validate(['avatar' => ['required', 'image', 'max:5120']]);
        $path = $data['avatar']->store('avatars', 'public');
        $url = Storage::disk('public')->url($path);
        $request->user()->update(['avatar_url' => $url]);
        return response()->json(['data' => new UserResource($request->user()->fresh())]);
    }
}
