<?php

namespace App\Models;

use App\Casts\LocalDateCast;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class StepFlag extends Model
{
    /** @use HasFactory<\Database\Factories\StepFlagFactory> */
    use HasFactory;

    public const REASON_RATE_EXCEEDED = 'rate_exceeded';
    public const REASON_DAILY_EXCEEDED = 'daily_exceeded';
    public const REASON_UNIFORM_PATTERN = 'uniform_pattern';
    public const REASON_MANUAL_ENTRY = 'manual_entry';
    public const REASON_FUTURE_TIMESTAMP = 'future_timestamp';
    public const REASON_OVERLAP = 'overlap';
    public const REASON_IMPOSSIBLE_JUMP = 'impossible_jump';

    public const SEVERITY_LOW = 'low';
    public const SEVERITY_MEDIUM = 'medium';
    public const SEVERITY_HIGH = 'high';

    public const STATUS_PENDING = 'pending';
    public const STATUS_APPROVED = 'approved';
    public const STATUS_REJECTED = 'rejected';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'date',
        'reason',
        'severity',
        'details',
        'status',
        'reviewed_at',
        'decision',
        'reviewed_by',
        'metadata',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'date' => LocalDateCast::class,
            'reviewed_at' => 'datetime',
            'details' => 'array',
            'metadata' => 'array',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function reviewer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'reviewed_by');
    }
}
