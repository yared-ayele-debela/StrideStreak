<?php

namespace App\Services;

use Illuminate\Validation\ValidationException;

/**
 * Pluggable content moderation contract for profanity and spam checks across
 * posts, captions, and comments. Bind any custom implementation in AppServiceProvider.
 */
interface ContentModerationService
{
    public function isClean(?string $text): bool;

    /**
     * @throws ValidationException when content violates moderation rules.
     */
    public function assertClean(?string $text, string $field = 'body'): void;
}
