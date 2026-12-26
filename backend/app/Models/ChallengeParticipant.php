<?php

namespace App\Models;

use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ChallengeParticipant extends Model
{
    /** @use HasFactory<\Database\Factories\ChallengeParticipantFactory> */
    use HasFactory;

    public const STATUS_INVITED = 'invited';
    public const STATUS_ACCEPTED = 'accepted';
    public const STATUS_DECLINED = 'declined';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'challenge_id',
        'user_id',
        'status',
        'total_steps',
        'joined_at',
        'invited_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'total_steps' => 'integer',
            'joined_at' => 'datetime',
            'invited_at' => 'datetime',
        ];
    }

    public function challenge(): BelongsTo
    {
        return $this->belongsTo(Challenge::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function isInviteExpired(): bool
    {
        if ($this->status !== self::STATUS_INVITED) {
            return false;
        }

        $anchor = $this->invited_at ?? $this->created_at;
        if ($anchor === null) {
            return false;
        }

        return CarbonImmutable::instance($anchor)
            ->utc()
            ->addHours(Challenge::INVITE_EXPIRY_HOURS)
            ->lte(CarbonImmutable::now('UTC'));
    }
}
