<?php

namespace App\Events;

use App\Models\Badge;
use App\Models\User;
use App\Models\UserBadge;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

class BadgeEarned
{
    use Dispatchable, SerializesModels;

    public function __construct(
        public readonly User $user,
        public readonly Badge $badge,
        public readonly UserBadge $userBadge,
    ) {}
}
