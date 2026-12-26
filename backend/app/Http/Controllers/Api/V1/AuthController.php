<?php

namespace App\Http\Controllers\Api\V1;

use App\Actions\Auth\AuthenticateWithGoogleAction;
use App\Actions\Auth\RegisterUserAction;
use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ForgotPasswordRequest;
use App\Http\Requests\Api\V1\GoogleAuthRequest;
use App\Http\Requests\Api\V1\LoginRequest;
use App\Http\Requests\Api\V1\RegisterRequest;
use App\Http\Requests\Api\V1\ResetPasswordRequest;
use App\Http\Resources\UserResource;
use App\Models\Follow;
use App\Models\User;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    public function register(
        RegisterRequest $request,
        RegisterUserAction $action,
    ): JsonResponse {
        $result = $action->execute($request->validated());

        return response()->json([
            'user' => new UserResource($result['user']),
            'token' => $result['token'],
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $credentials = $request->validated();

        $user = User::withTrashed()->where('email', $credentials['email'])->first();

        if (! $user || ! $user->password || ! Hash::check($credentials['password'], $user->password)) {
            return ApiResponse::error(
                message: 'Invalid email or password.',
                code: 'INVALID_CREDENTIALS',
                status: 401,
            );
        }

        // If pending deletion within the grace period, cancel deletion and restore the account.
        $restoredFromDeletion = false;
        if ($user->trashed()) {
            if ($user->deletion_scheduled_at === null || $user->deletion_scheduled_at->isPast()) {
                return ApiResponse::error(
                    message: 'This account is no longer active.',
                    code: 'ACCOUNT_DELETED',
                    status: 403,
                );
            }

            $this->restorePendingAccount($user);
            $restoredFromDeletion = true;
        }

        $user->forceFill(['last_seen_at' => now()->utc()])->saveQuietly();
        $token = $user->createToken($request->string('device_name')->toString() ?: 'mobile-api')->plainTextToken;

        return response()->json([
            'user' => new UserResource($user->fresh()),
            'token' => $token,
            'restored_from_deletion' => $restoredFromDeletion,
        ]);
    }

    /**
     * POST /api/v1/auth/refresh — rotate current Sanctum token for a fresh 30-day token.
     */
    public function refresh(Request $request): JsonResponse
    {
        $user = $request->user();
        $current = $user->currentAccessToken();
        $deviceName = $current?->name ?: 'mobile-api';
        $current?->delete();

        $token = $user->createToken($deviceName)->plainTextToken;

        return response()->json([
            'token' => $token,
            'expires_in_minutes' => config('sanctum.expiration'),
        ]);
    }

    private function restorePendingAccount(User $user): void
    {
        DB::transaction(function () use ($user): void {
            $user->restore();
            $user->forceFill(['deletion_scheduled_at' => null])->saveQuietly();

            $acceptedFollowingIds = Follow::query()
                ->where('follower_id', $user->id)
                ->where('status', Follow::STATUS_ACCEPTED)
                ->pluck('following_id')
                ->all();

            if ($acceptedFollowingIds !== []) {
                User::whereIn('id', $acceptedFollowingIds)->increment('followers_count');
            }

            $acceptedFollowerIds = Follow::query()
                ->where('following_id', $user->id)
                ->where('status', Follow::STATUS_ACCEPTED)
                ->pluck('follower_id')
                ->all();

            if ($acceptedFollowerIds !== []) {
                User::whereIn('id', $acceptedFollowerIds)->increment('following_count');
            }
        });
    }

    public function google(
        GoogleAuthRequest $request,
        AuthenticateWithGoogleAction $action,
    ): JsonResponse {
        $result = $action->execute($request->validated('id_token'));

        return response()->json([
            'user' => new UserResource($result['user']),
            'token' => $result['token'],
            'is_new_user' => $result['is_new_user'],
        ], $result['is_new_user'] ? 201 : 200);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()?->delete();

        return response()->json([
            'message' => 'Signed out.',
        ]);
    }

    public function logoutAll(Request $request): JsonResponse
    {
        $request->user()->tokens()->delete();

        return response()->json([
            'message' => 'Signed out from all devices.',
        ]);
    }

    public function forgotPassword(ForgotPasswordRequest $request): JsonResponse
    {
        // Trigger Laravel's password broker (dispatches QueuedResetPasswordNotification).
        // Always return 200 to prevent account enumeration.
        Password::sendResetLink($request->only('email'));

        return response()->json([
            'message' => 'If an account exists for that email, a password reset link has been queued.',
        ]);
    }

    public function resetPassword(ResetPasswordRequest $request): JsonResponse
    {
        $status = Password::reset(
            $request->only('email', 'password', 'password_confirmation', 'token'),
            function (User $user, string $password): void {
                $user->forceFill([
                    'password' => Hash::make($password),
                    'remember_token' => Str::random(60),
                ])->save();

                // Revoke existing mobile tokens after a password reset.
                $user->tokens()->delete();
            },
        );

        if ($status !== Password::PASSWORD_RESET) {
            throw ValidationException::withMessages([
                'token' => [__($status)],
            ]);
        }

        return response()->json([
            'message' => 'Password has been reset.',
        ]);
    }

    public function me(Request $request): UserResource
    {
        return new UserResource($request->user());
    }
}
