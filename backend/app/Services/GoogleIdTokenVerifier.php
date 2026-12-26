<?php

namespace App\Services;

use Illuminate\Auth\AuthenticationException;

interface GoogleIdTokenVerifier
{
    /**
     * Verify a Google ID token issued by the Flutter google_sign_in client.
     *
     * @throws AuthenticationException when the token is invalid, expired, or has a mismatched audience.
     */
    public function verify(string $idToken): GoogleUserProfile;
}
