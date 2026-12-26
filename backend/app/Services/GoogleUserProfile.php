<?php

namespace App\Services;

final readonly class GoogleUserProfile
{
    public function __construct(
        public string $googleId,
        public string $email,
        public string $name,
        public ?string $avatarUrl = null,
        public bool $emailVerified = true,
    ) {}
}
