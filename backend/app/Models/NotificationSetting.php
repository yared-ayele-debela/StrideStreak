<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class NotificationSetting extends Model
{
    use HasFactory;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'streak_reminders',
        'cheers',
        'follows',
        'challenges',
        'leagues',
        'likes_comments',
        'reminder_time',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'streak_reminders' => 'boolean',
            'cheers' => 'boolean',
            'follows' => 'boolean',
            'challenges' => 'boolean',
            'leagues' => 'boolean',
            'likes_comments' => 'boolean',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public static function forUser(User $user): self
    {
        return self::firstOrCreate(
            ['user_id' => $user->id],
            [
                'streak_reminders' => true,
                'cheers' => true,
                'follows' => true,
                'challenges' => true,
                'leagues' => true,
                'likes_comments' => true,
                'reminder_time' => '20:00',
            ],
        );
    }
}
