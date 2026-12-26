<?php

namespace App\Models;

use App\Notifications\QueuedResetPasswordNotification;
use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    /** @use HasFactory<\Database\Factories\UserFactory> */
    use HasApiTokens, HasFactory, Notifiable, SoftDeletes;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'name',
        'username',
        'email',
        'password',
        'google_id',
        'avatar_path',
        'avatar_url',
        'bio',
        'daily_goal',
        'daily_step_goal',
        'timezone',
        'is_private',
        'notifications_enabled',
        'followers_count',
        'following_count',
        'total_steps',
        'onboarding_completed_at',
        'last_seen_at',
        'deletion_scheduled_at',
        'email_verified_at',
        'is_admin',
        'shadow_excluded',
        'leaderboard_excluded',
        'current_tier_id',
        'badges',
    ];

    /**
     * @var list<string>
     */
    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected static function booted(): void
    {
        // Keep daily_goal and legacy daily_step_goal synchronized so both new
        // endpoints and existing streak services share the same target value.
        static::saving(function (User $user): void {
            if ($user->isDirty('daily_goal') && ! $user->isDirty('daily_step_goal')) {
                $user->daily_step_goal = $user->daily_goal;
            } elseif ($user->isDirty('daily_step_goal') && ! $user->isDirty('daily_goal')) {
                $user->daily_goal = $user->daily_step_goal;
            } elseif ($user->daily_goal === null && $user->daily_step_goal !== null) {
                $user->daily_goal = $user->daily_step_goal;
            } elseif ($user->daily_step_goal === null && $user->daily_goal !== null) {
                $user->daily_step_goal = $user->daily_goal;
            }
        });
    }

    /**
     * Always store usernames in lowercase to guarantee case-insensitive uniqueness.
     */
    protected function username(): Attribute
    {
        return Attribute::make(
            set: fn (?string $value): ?string => $value !== null ? mb_strtolower(trim($value)) : null,
        );
    }

    /**
     * Always store emails in lowercase.
     */
    protected function email(): Attribute
    {
        return Attribute::make(
            set: fn (?string $value): ?string => $value !== null ? mb_strtolower(trim($value)) : null,
        );
    }

    /**
     * Resolve a public S3/MinIO URL from avatar_path when present.
     */
    public function resolvedAvatarUrl(): ?string
    {
        if ($this->avatar_path) {
            return Storage::disk('s3')->url($this->avatar_path);
        }

        return $this->avatar_url;
    }

    /**
     * Dispatch password reset emails onto the Redis queue.
     */
    public function sendPasswordResetNotification($token): void
    {
        $this->notify(new QueuedResetPasswordNotification($token));
    }

    public function deviceTokens(): HasMany
    {
        return $this->hasMany(DeviceToken::class);
    }

    public function dailySteps(): HasMany
    {
        return $this->hasMany(DailyStep::class);
    }

    public function stepBatches(): HasMany
    {
        return $this->hasMany(StepBatch::class);
    }

    public function streak(): HasOne
    {
        return $this->hasOne(Streak::class);
    }

    public function streakFreezes(): HasMany
    {
        return $this->hasMany(StreakFreeze::class);
    }

    public function streakDays(): HasMany
    {
        return $this->hasMany(StreakDay::class);
    }

    public function sentFollows(): HasMany
    {
        return $this->hasMany(Follow::class, 'follower_id');
    }

    public function receivedFollows(): HasMany
    {
        return $this->hasMany(Follow::class, 'following_id');
    }

    public function blocks(): HasMany
    {
        return $this->hasMany(Block::class, 'blocker_id');
    }

    public function blockedBy(): HasMany
    {
        return $this->hasMany(Block::class, 'blocked_id');
    }

    public function recentSearches(): HasMany
    {
        return $this->hasMany(RecentSearch::class);
    }

    public function appNotifications(): HasMany
    {
        return $this->hasMany(AppNotification::class);
    }

    public function notificationSetting(): HasOne
    {
        return $this->hasOne(NotificationSetting::class);
    }

    public function sentCheers(): HasMany
    {
        return $this->hasMany(Cheer::class, 'from_user_id');
    }

    public function receivedCheers(): HasMany
    {
        return $this->hasMany(Cheer::class, 'to_user_id');
    }

    public function posts(): HasMany
    {
        return $this->hasMany(Post::class);
    }

    public function walks(): HasMany
    {
        return $this->hasMany(Walk::class);
    }

    public function userBadges(): HasMany
    {
        return $this->hasMany(UserBadge::class);
    }

    public function currentTier(): \Illuminate\Database\Eloquent\Relations\BelongsTo
    {
        return $this->belongsTo(LeagueTier::class, 'current_tier_id');
    }

    public function leagueMemberships(): HasMany
    {
        return $this->hasMany(LeagueMember::class);
    }

    public function devices(): HasMany
    {
        return $this->hasMany(UserDevice::class);
    }

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'onboarding_completed_at' => 'datetime',
            'last_seen_at' => 'datetime',
            'deletion_scheduled_at' => 'datetime',
            'password' => 'hashed',
            'daily_goal' => 'integer',
            'daily_step_goal' => 'integer',
            'is_private' => 'boolean',
            'notifications_enabled' => 'boolean',
            'is_admin' => 'boolean',
            'shadow_excluded' => 'boolean',
            'leaderboard_excluded' => 'boolean',
            'current_tier_id' => 'integer',
            'followers_count' => 'integer',
            'following_count' => 'integer',
            'total_steps' => 'integer',
            'badges' => 'array',
        ];
    }
}
