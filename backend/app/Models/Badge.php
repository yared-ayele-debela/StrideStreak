<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Badge extends Model
{
    use HasFactory;

    public const RULE_TOTAL_STEPS = 'total_steps';
    public const RULE_STREAK = 'streak';
    public const RULE_DAY_STEPS = 'day_steps';
    public const RULE_CHALLENGE_WINS = 'challenge_wins';
    public const RULE_LEAGUE_PROMOTIONS = 'league_promotions';
    public const RULE_POSTS = 'posts';
    public const RULE_FOLLOWERS = 'followers';

    /**
     * Major badges that automatically publish a `type = badge` celebration post.
     *
     * @var list<string>
     */
    public const MAJOR_KEYS = [
        'streak_30',
        'streak_100',
        'streak_365',
        'total_1m_steps',
    ];

    /**
     * @var list<string>
     */
    protected $fillable = [
        'key',
        'name',
        'description',
        'icon',
        'rule_type',
        'threshold',
        'tier',
        'sort_order',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'threshold' => 'integer',
            'sort_order' => 'integer',
        ];
    }

    public function userBadges(): HasMany
    {
        return $this->hasMany(UserBadge::class);
    }

    public function isMajor(): bool
    {
        return in_array($this->key, self::MAJOR_KEYS, true);
    }
}
