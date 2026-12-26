<?php

namespace App\Models;

use App\Casts\LocalDateCast;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Str;

class Challenge extends Model
{
    /** @use HasFactory<\Database\Factories\ChallengeFactory> */
    use HasFactory;

    public const TYPE_DUEL = 'duel';
    public const TYPE_GROUP = 'group';

    public const TYPES = [
        self::TYPE_DUEL,
        self::TYPE_GROUP,
    ];

    public const DURATIONS = [3, 7, 14];

    public const STATUS_PENDING = 'pending';
    public const STATUS_ACTIVE = 'active';
    public const STATUS_COMPLETED = 'completed';
    public const STATUS_CANCELLED = 'cancelled';

    public const MAX_PARTICIPANTS = 10;
    public const DUEL_PARTICIPANTS = 2;
    public const INVITE_EXPIRY_HOURS = 48;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'creator_id',
        'name',
        'type',
        'duration_days',
        'start_date',
        'end_date',
        'status',
        'winner_id',
        'is_tie',
        'share_code',
    ];

    protected static function booted(): void
    {
        static::creating(function (Challenge $challenge): void {
            if (! $challenge->share_code) {
                $challenge->share_code = self::generateUniqueShareCode();
            }
            if (! $challenge->status) {
                $challenge->status = self::STATUS_PENDING;
            }
            if (! $challenge->type) {
                $challenge->type = self::TYPE_GROUP;
            }
            if (! $challenge->duration_days) {
                $challenge->duration_days = 7;
            }
        });
    }

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'duration_days' => 'integer',
            'start_date' => LocalDateCast::class,
            'end_date' => LocalDateCast::class,
            'is_tie' => 'boolean',
        ];
    }

    public static function generateUniqueShareCode(): string
    {
        do {
            $code = Str::lower(Str::random(10));
        } while (self::where('share_code', $code)->exists());

        return $code;
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'creator_id');
    }

    public function winner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'winner_id');
    }

    public function participants(): HasMany
    {
        return $this->hasMany(ChallengeParticipant::class);
    }

    public function acceptedParticipants(): HasMany
    {
        return $this->hasMany(ChallengeParticipant::class)
            ->where('status', ChallengeParticipant::STATUS_ACCEPTED);
    }

    public function dailySteps(): HasMany
    {
        return $this->hasMany(ChallengeDailyStep::class);
    }

    public function deepLink(): string
    {
        return "stridestreak://challenge/{$this->id}";
    }

    public function shareUrl(): string
    {
        $base = rtrim((string) config('app.url', 'https://stridestreak.app'), '/');

        return "{$base}/c/{$this->share_code}";
    }

    public function hasStarted(): bool
    {
        if ($this->status === self::STATUS_ACTIVE || $this->status === self::STATUS_COMPLETED) {
            return true;
        }

        if ($this->type === self::TYPE_GROUP && $this->start_date !== null) {
            return CarbonImmutable::now('UTC')->toDateString() >= $this->start_date->toDateString();
        }

        return false;
    }

    public function timeLeftSeconds(): int
    {
        if ($this->status !== self::STATUS_ACTIVE || $this->end_date === null) {
            return 0;
        }

        $end = CarbonImmutable::parse($this->end_date->toDateString(), 'UTC')->endOfDay();

        return max(0, (int) CarbonImmutable::now('UTC')->diffInSeconds($end, false));
    }
}
