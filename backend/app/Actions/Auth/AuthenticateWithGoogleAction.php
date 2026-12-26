<?php

namespace App\Actions\Auth;

use App\Events\UserRegistered;
use App\Models\User;
use App\Services\GoogleIdTokenVerifier;

class AuthenticateWithGoogleAction
{
    public function __construct(
        private readonly GoogleIdTokenVerifier $verifier,
    ) {}

    /**
     * Verify a Google ID token, then find, link, or create the corresponding user.
     *
     * @return array{user: User, token: string, is_new_user: bool}
     */
    public function execute(string $idToken): array
    {
        $profile = $this->verifier->verify($idToken);
        $isNewUser = false;

        $user = User::withTrashed()->where('google_id', $profile->googleId)->first();

        if (! $user) {
            // Link to an existing email/password account if the email matches.
            $user = User::withTrashed()->where('email', $profile->email)->first();

            if ($user) {
                if ($user->trashed() && $user->deletion_scheduled_at?->isFuture()) {
                    $user->restore();
                    $user->forceFill(['deletion_scheduled_at' => null])->saveQuietly();
                }

                $user->forceFill([
                    'google_id' => $profile->googleId,
                    'email_verified_at' => $user->email_verified_at ?? now()->utc(),
                    'avatar_url' => $user->avatar_url ?? $profile->avatarUrl,
                    'last_seen_at' => now()->utc(),
                ])->save();
            } else {
                $user = User::create([
                    'name' => $profile->name,
                    'email' => $profile->email,
                    'password' => null,
                    'google_id' => $profile->googleId,
                    'avatar_url' => $profile->avatarUrl,
                    'daily_goal' => 8000,
                    'daily_step_goal' => 8000,
                    'timezone' => 'UTC',
                    'is_private' => false,
                    'email_verified_at' => now()->utc(),
                    'last_seen_at' => now()->utc(),
                ]);
                $isNewUser = true;
                event(new UserRegistered($user, provider: 'google'));
            }
        } else {
            if ($user->trashed() && $user->deletion_scheduled_at?->isFuture()) {
                $user->restore();
                $user->forceFill(['deletion_scheduled_at' => null])->saveQuietly();
            }
            $user->forceFill(['last_seen_at' => now()->utc()])->saveQuietly();
        }

        $token = $user->createToken('mobile-google')->plainTextToken;

        return [
            'user' => $user->fresh(),
            'token' => $token,
            'is_new_user' => $isNewUser,
        ];
    }
}
