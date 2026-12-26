<?php

namespace App\Support;

use App\Models\User;
use Carbon\CarbonImmutable;
use Carbon\CarbonInterface;

/**
 * Resolves a user's local calendar date (YYYY-MM-DD) using their IANA timezone.
 * All timestamps in StrideStreak are stored/returned in ISO 8601 UTC, while
 * user-day records (daily steps, streaks) use the user's local date.
 */
final class UserLocalDate
{
    public static function forUser(User $user, ?CarbonInterface $utcTime = null): string
    {
        $tz = $user->timezone ?: 'UTC';
        $instant = $utcTime ? CarbonImmutable::instance($utcTime)->utc() : CarbonImmutable::now('UTC');

        return $instant->setTimezone($tz)->toDateString();
    }

    public static function toIso8601Utc(?CarbonInterface $timestamp): ?string
    {
        return $timestamp?->copy()->utc()->toIso8601ZuluString();
    }
}
