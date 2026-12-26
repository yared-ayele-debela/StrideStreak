<?php

namespace App\Models;

use App\Casts\LocalDateCast;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DailyStep extends Model
{
    /** @use HasFactory<\Database\Factories\DailyStepFactory> */
    use HasFactory;

    public const SOURCE_HEALTH_CONNECT = 'health_connect';
    public const SOURCE_HEALTHKIT = 'healthkit';
    public const SOURCE_PEDOMETER = 'pedometer';

    public const VALIDATION_CLEAN = 'clean';
    public const VALIDATION_HELD = 'held';
    public const VALIDATION_REJECTED = 'rejected';

    /**
     * @var list<string>
     */
    public const ALLOWED_SOURCES = [
        self::SOURCE_HEALTH_CONNECT,
        self::SOURCE_HEALTHKIT,
        self::SOURCE_PEDOMETER,
    ];

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'date',
        'steps',
        'distance_m',
        'calories',
        'active_minutes',
        'source',
        'is_manual',
        'synced_at',
        'is_validated',
        'device_id',
        'batch_start_at',
        'batch_end_at',
        'validation_status',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'date' => LocalDateCast::class,
            'steps' => 'integer',
            'distance_m' => 'integer',
            'calories' => 'integer',
            'active_minutes' => 'integer',
            'is_manual' => 'boolean',
            'synced_at' => 'datetime',
            'is_validated' => 'boolean',
            'batch_start_at' => 'datetime',
            'batch_end_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
