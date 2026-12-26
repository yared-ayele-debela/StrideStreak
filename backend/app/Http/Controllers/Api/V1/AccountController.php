<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ChangeEmailRequest;
use App\Http\Requests\Api\V1\ChangePasswordRequest;
use App\Http\Requests\Api\V1\DeleteAccountRequest;
use App\Http\Resources\SessionResource;
use App\Http\Resources\UserResource;
use App\Jobs\ExportUserDataJob;
use App\Jobs\PermanentlyDeleteUserJob;
use App\Mail\VerifyEmailChangeMail;
use App\Models\EmailChangeRequest;
use App\Models\Follow;
use App\Models\User;
use App\Models\UserConsent;
use App\Services\GoogleIdTokenVerifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class AccountController extends Controller
{
    /**
     * POST /api/v1/me/change-password
     */
    public function changePassword(ChangePasswordRequest $request): JsonResponse
    {
        $user = $request->user();

        if (! $user->password || ! Hash::check((string) $request->validated('current_password'), $user->password)) {
            throw ValidationException::withMessages([
                'current_password' => ['The provided current password is incorrect.'],
            ]);
        }

        $user->forceFill([
            'password' => Hash::make((string) $request->validated('password')),
            'remember_token' => Str::random(60),
        ])->save();

        // Revoke all other sessions while keeping the current active token.
        $currentId = $user->currentAccessToken()?->id;
        $user->tokens()
            ->when($currentId !== null, fn ($q) => $q->where('id', '!=', $currentId))
            ->delete();

        return response()->json([
            'message' => 'Password updated successfully.',
        ]);
    }

    /**
     * POST /api/v1/me/change-email
     */
    public function requestEmailChange(ChangeEmailRequest $request): JsonResponse
    {
        $user = $request->user();

        if ($user->password !== null && $request->filled('current_password')) {
            if (! Hash::check((string) $request->validated('current_password'), $user->password)) {
                throw ValidationException::withMessages([
                    'current_password' => ['The provided current password is incorrect.'],
                ]);
            }
        }

        $newEmail = mb_strtolower(trim((string) $request->validated('email')));
        $token = Str::random(64);
        $expiresAt = now()->utc()->addHours(24);

        EmailChangeRequest::where('user_id', $user->id)->whereNull('confirmed_at')->delete();

        $changeRequest = EmailChangeRequest::create([
            'user_id' => $user->id,
            'new_email' => $newEmail,
            'token' => $token,
            'expires_at' => $expiresAt,
        ]);

        Mail::to($newEmail)->queue(new VerifyEmailChangeMail(
            token: $token,
            newEmail: $newEmail,
            expiresAtIso: $expiresAt->toIso8601ZuluString(),
        ));

        return response()->json([
            'data' => [
                'id' => $changeRequest->id,
                'new_email' => $newEmail,
                'expires_at' => $expiresAt->toIso8601ZuluString(),
            ],
            'message' => 'Verification email queued to the new address.',
        ], 202);
    }

    /**
     * POST /api/v1/me/change-email/confirm
     */
    public function confirmEmailChange(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'token' => ['required', 'string'],
        ]);

        $changeRequest = EmailChangeRequest::query()
            ->with('user')
            ->where('token', $validated['token'])
            ->whereNull('confirmed_at')
            ->first();

        if ($changeRequest === null || $changeRequest->expires_at->isPast()) {
            throw ValidationException::withMessages([
                'token' => ['This email confirmation token is invalid or has expired.'],
            ]);
        }

        $user = $changeRequest->user;
        if ($user === null) {
            throw ValidationException::withMessages([
                'token' => ['Account no longer exists.'],
            ]);
        }

        $alreadyTaken = User::withTrashed()
            ->where('email', $changeRequest->new_email)
            ->where('id', '!=', $user->id)
            ->exists();

        if ($alreadyTaken) {
            throw ValidationException::withMessages([
                'email' => ['This email address is already in use.'],
            ]);
        }

        DB::transaction(function () use ($user, $changeRequest): void {
            $user->forceFill([
                'email' => $changeRequest->new_email,
                'email_verified_at' => now()->utc(),
            ])->save();

            $changeRequest->update(['confirmed_at' => now()->utc()]);
        });

        return response()->json([
            'data' => new UserResource($user->fresh()),
            'message' => 'Email address confirmed and updated.',
        ]);
    }

    /**
     * GET /api/v1/me/sessions
     */
    public function sessions(Request $request): JsonResponse
    {
        $tokens = $request->user()
            ->tokens()
            ->orderByDesc('last_used_at')
            ->orderByDesc('id')
            ->get();

        return response()->json([
            'data' => SessionResource::collection($tokens),
        ]);
    }

    /**
     * DELETE /api/v1/me/sessions/{tokenId}
     */
    public function revokeSession(Request $request, int $tokenId): Response
    {
        $token = $request->user()->tokens()->where('id', $tokenId)->first();
        if ($token === null) {
            abort(404, 'Session not found.');
        }

        $token->delete();

        return response()->noContent();
    }

    /**
     * DELETE /api/v1/me
     *
     * Requires password (or fresh Google id_token for Google accounts).
     * Immediately revokes all tokens, soft-deletes the user (hiding everywhere
     * and fixing follow counters), and queues PermanentlyDeleteUserJob after the
     * configurable 7-day grace period.
     */
    public function destroyAccount(
        DeleteAccountRequest $request,
        GoogleIdTokenVerifier $googleVerifier,
    ): JsonResponse {
        $user = $request->user();

        if ($user->password !== null && $request->filled('password')) {
            if (! Hash::check((string) $request->validated('password'), $user->password)) {
                throw ValidationException::withMessages([
                    'password' => ['The provided password is incorrect.'],
                ]);
            }
        } elseif ($request->filled('id_token') && $user->google_id !== null) {
            $googleProfile = $googleVerifier->verify((string) $request->validated('id_token'));
            if ($googleProfile->googleId !== $user->google_id) {
                throw ValidationException::withMessages([
                    'id_token' => ['Google account does not match the signed-in user.'],
                ]);
            }
        } else {
            throw ValidationException::withMessages([
                'password' => ['Valid password or Google authentication token is required.'],
            ]);
        }

        $graceDays = max(1, (int) config('stride.gdpr.deletion_grace_days', 7));
        $scheduledAt = now()->utc()->addDays($graceDays);

        DB::transaction(function () use ($user, $scheduledAt): void {
            // Adjust followers/following counters for neighbors so soft-deleted users never skew counts.
            $acceptedFollowingIds = Follow::query()
                ->where('follower_id', $user->id)
                ->where('status', Follow::STATUS_ACCEPTED)
                ->pluck('following_id')
                ->all();

            if ($acceptedFollowingIds !== []) {
                User::whereIn('id', $acceptedFollowingIds)
                    ->where('followers_count', '>', 0)
                    ->decrement('followers_count');
            }

            $acceptedFollowerIds = Follow::query()
                ->where('following_id', $user->id)
                ->where('status', Follow::STATUS_ACCEPTED)
                ->pluck('follower_id')
                ->all();

            if ($acceptedFollowerIds !== []) {
                User::whereIn('id', $acceptedFollowerIds)
                    ->where('following_count', '>', 0)
                    ->decrement('following_count');
            }

            $user->tokens()->delete();
            $user->forceFill(['deletion_scheduled_at' => $scheduledAt])->saveQuietly();
            $user->delete(); // soft delete
        });

        PermanentlyDeleteUserJob::dispatch($user->id)
            ->onQueue('long')
            ->delay($scheduledAt);

        return response()->json([
            'data' => [
                'status' => 'pending_deletion',
                'deletion_scheduled_at' => $scheduledAt->toIso8601ZuluString(),
                'grace_period_days' => $graceDays,
            ],
            'message' => "Account scheduled for permanent deletion after {$graceDays} days. Log back in before then to cancel.",
        ]);
    }

    /**
     * POST /api/v1/me/export
     */
    public function requestExport(Request $request): JsonResponse
    {
        ExportUserDataJob::dispatch($request->user()->id)
            ->onQueue('long');

        return response()->json([
            'data' => [
                'status' => 'queued',
            ],
            'message' => 'Your data export has been queued. You will receive an email with a 24-hour signed download link shortly.',
        ], 202);
    }

    /**
     * POST /api/v1/me/consent
     */
    public function recordConsent(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'terms_version' => ['required', 'string', 'max:32'],
            'privacy_version' => ['required', 'string', 'max:32'],
        ]);

        $consent = UserConsent::create([
            'user_id' => $request->user()->id,
            'terms_version' => $validated['terms_version'],
            'privacy_version' => $validated['privacy_version'],
            'accepted_at' => now()->utc(),
            'ip_address' => $request->ip(),
        ]);

        return response()->json([
            'data' => [
                'id' => $consent->id,
                'terms_version' => $consent->terms_version,
                'privacy_version' => $consent->privacy_version,
                'accepted_at' => $consent->accepted_at->utc()->toIso8601ZuluString(),
            ],
        ], 201);
    }
}
