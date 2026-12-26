<?php

namespace App\Models;

use App\Casts\LocalDateCast;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class StreakDay extends Model
{
    /** @use HasFactory<\Database\Factories\StreakDayFactory> */
    use HasFactory;

    public const STATUS_MET = 'met';
    public const STATUS_FROZEN = 'frozen';
    public const STATUS_MISSED = 'missed';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'date',
        'status',
        'is_provisional',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'date' => LocalDateCast::class,
            'is_provisional' => 'boolean',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
