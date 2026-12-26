<?php

namespace App\Services;

use App\Models\User;

/**
 * Enforces StrideStreak username rules:
 *  - Normalized lowercase
 *  - 3 to 20 characters
 *  - Only ASCII lowercase letters, digits, and underscores (^[a-z0-9_]{3,20}$)
 *  - Reserved system/brand handles blocked
 *  - Unique across all users (including soft-deleted accounts)
 */
class UsernameAvailabilityService
{
    /**
     * @var list<string>
     */
    public const RESERVED_WORDS = [
        'about',
        'account',
        'admin',
        'administrator',
        'api',
        'app',
        'auth',
        'billing',
        'challenges',
        'cheers',
        'config',
        'devices',
        'discover',
        'feed',
        'help',
        'home',
        'leaderboard',
        'league',
        'leagues',
        'login',
        'logout',
        'me',
        'mod',
        'moderator',
        'notifications',
        'null',
        'official',
        'onboarding',
        'privacy',
        'profile',
        'register',
        'root',
        'search',
        'settings',
        'staff',
        'steps',
        'streak',
        'streaks',
        'stride',
        'stridestreak',
        'support',
        'system',
        'team',
        'terms',
        'undefined',
        'user',
        'usernames',
        'users',
        'walks',
        'www',
    ];

    public function normalize(string $username): string
    {
        return mb_strtolower(trim($username));
    }

    /**
     * @return array{username: string, available: bool, reason: ?string}
     */
    public function check(string $rawUsername, ?int $ignoreUserId = null): array
    {
        $username = $this->normalize($rawUsername);

        if (strlen($username) < 3 || strlen($username) > 20) {
            return [
                'username' => $username,
                'available' => false,
                'reason' => 'Username must be between 3 and 20 characters.',
            ];
        }

        if (! preg_match('/^[a-z0-9_]+$/', $username)) {
            return [
                'username' => $username,
                'available' => false,
                'reason' => 'Username may only contain letters, numbers, and underscores.',
            ];
        }

        if (in_array($username, self::RESERVED_WORDS, true)) {
            return [
                'username' => $username,
                'available' => false,
                'reason' => 'This username is reserved.',
            ];
        }

        $query = User::withTrashed()->where('username', $username);
        if ($ignoreUserId !== null) {
            $query->where('id', '!=', $ignoreUserId);
        }

        if ($query->exists()) {
            return [
                'username' => $username,
                'available' => false,
                'reason' => 'This username is already taken.',
            ];
        }

        return [
            'username' => $username,
            'available' => true,
            'reason' => null,
        ];
    }
}
