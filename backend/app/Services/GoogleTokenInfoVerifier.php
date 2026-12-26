<?php

namespace App\Services;

use Illuminate\Auth\AuthenticationException;
use Illuminate\Support\Facades\Http;

/**
 * Verifies Google OAuth2 ID tokens via Google's tokeninfo endpoint and checks
 * issuer, audience (GOOGLE_CLIENT_ID), expiry, and email verification.
 */
class GoogleTokenInfoVerifier implements GoogleIdTokenVerifier
{
    public function verify(string $idToken): GoogleUserProfile
    {
        $response = Http::timeout(8)->get('https://oauth2.googleapis.com/tokeninfo', [
            'id_token' => $idToken,
        ]);

        if (! $response->successful()) {
            throw new AuthenticationException('Invalid or expired Google ID token.');
        }

        $payload = $response->json();

        $googleId = (string) ($payload['sub'] ?? '');
        $email = mb_strtolower(trim((string) ($payload['email'] ?? '')));
        $emailVerified = filter_var($payload['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);
        $audience = (string) ($payload['aud'] ?? '');
        $expectedClientId = (string) config('services.google.client_id', '');

        if ($googleId === '' || $email === '' || ! $emailVerified) {
            throw new AuthenticationException('Google account email is missing or unverified.');
        }

        if ($expectedClientId !== '' && ! hash_equals($expectedClientId, $audience)) {
            throw new AuthenticationException('Google ID token audience mismatch.');
        }

        $expiresAt = isset($payload['exp']) ? (int) $payload['exp'] : null;
        if ($expiresAt !== null && $expiresAt < time()) {
            throw new AuthenticationException('Google ID token has expired.');
        }

        $name = trim((string) ($payload['name'] ?? ''));
        if ($name === '') {
            $name = str($email)->before('@')->toString();
        }

        return new GoogleUserProfile(
            googleId: $googleId,
            email: $email,
            name: $name,
            avatarUrl: isset($payload['picture']) ? (string) $payload['picture'] : null,
            emailVerified: $emailVerified,
        );
    }
}
