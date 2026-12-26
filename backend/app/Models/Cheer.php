<?php

namespace App\Models;

use App\Casts\LocalDateCast;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Cheer extends Model
{
    use HasFactory;

    public const TYPE_CLAP = 'clap';
    public const TYPE_FIRE = 'fire';
    public const TYPE_MUSCLE = 'muscle';
    public const TYPE_HEART = 'heart';

    public const TYPES = [
        self::TYPE_CLAP,
        self::TYPE_FIRE,
        self::TYPE_MUSCLE,
        self::TYPE_HEART,
    ];

    /**
     * @var list<string>
     */
    protected $fillable = [
        'from_user_id',
        'to_user_id',
        'post_id',
        'type',
        'streak_days',
        'date',
        'target_key',
        'read_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'streak_days' => 'integer',
            'date' => LocalDateCast::class,
            'read_at' => 'datetime',
        ];
    }

    public function fromUser(): BelongsTo
    {
        return $this->belongsTo(User::class, 'from_user_id');
    }

    public function toUser(): BelongsTo
    {
        return $this->belongsTo(User::class, 'to_user_id');
    }

    public function post(): BelongsTo
    {
        return $this->belongsTo(Post::class);
    }
}
