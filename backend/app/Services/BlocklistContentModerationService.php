<?php

namespace App\Services;

use Illuminate\Validation\ValidationException;

/**
 * Default blocklist + basic link-spam content moderation service.
 */
class BlocklistContentModerationService implements ContentModerationService
{
    public function isClean(?string $text): bool
    {
        if ($text === null || trim($text) === '') {
            return true;
        }

        $normalized = mb_strtolower($text);
        $blockedWords = (array) config('stride.moderation.blocked_words', []);

        foreach ($blockedWords as $word) {
            $term = mb_strtolower(trim((string) $word));
            if ($term === '') {
                continue;
            }
            if (preg_match('/\b'.preg_quote($term, '/').'\b/u', $normalized) === 1) {
                return false;
            }
        }

        // Reject obvious multi-URL link spam (3+ URLs in a single short post/comment).
        if (preg_match_all('/https?:\/\/\S+/i', $text) >= 3) {
            return false;
        }

        return true;
    }

    public function assertClean(?string $text, string $field = 'body'): void
    {
        if (! $this->isClean($text)) {
            throw ValidationException::withMessages([
                $field => ['Your message contains disallowed or spam content.'],
            ]);
        }
    }
}
