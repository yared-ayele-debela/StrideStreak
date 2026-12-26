<?php

namespace App\Models;

use App\Casts\LocalDateCast;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Streak extends Model
{
    /** @use HasFactory<\Database\Factories\StreakFactory> */
    use HasFactory;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'current',
        'longest',
        'last_goal_date',
        'last_processed_date',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'current' => 'integer',
            'longest' => 'integer',
            'last_goal_date' => LocalDateCast::class,
            'last_processed_date' => LocalDateCast::class,
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
