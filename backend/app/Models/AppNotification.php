<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * In-app notification record persisted in the `notifications` table.
 */
class AppNotification extends Model
{
    use HasFactory;

    protected $table = 'notifications';

    public const TYPE_NEW_FOLLOWER = 'new_follower';
    public const TYPE_FOLLOW_REQUEST = 'follow_request';
    public const TYPE_FOLLOW_REQUEST_ACCEPTED = 'follow_request_accepted';
    public const TYPE_POST_LIKE = 'like';
    public const TYPE_POST_COMMENT = 'comment';
    public const TYPE_COMMENT_REPLY = 'reply';
    public const TYPE_LEAGUE_RESULT = 'league_result';
    public const TYPE_CHALLENGE_INVITE = 'challenge_invite';
    public const TYPE_CHALLENGE_ACCEPTED = 'challenge_accepted';
    public const TYPE_CHALLENGE_COMPLETED = 'challenge_completed';
    public const TYPE_CHALLENGE_RESULT = 'challenge_result';
    public const TYPE_CHEER = 'cheer';
    public const TYPE_BADGE_EARNED = 'badge_earned';
    public const TYPE_STREAK_AT_RISK = 'streak_at_risk';
    public const TYPE_GOAL_REACHED = 'goal_reached';
    public const TYPE_FOLLOWER = 'follower';
    public const TYPE_REQUEST_ACCEPTED = 'request_accepted';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'actor_id',
        'type',
        'title',
        'body',
        'data',
        'group_key',
        'read_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'data' => 'array',
            'read_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function actor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'actor_id');
    }
}
