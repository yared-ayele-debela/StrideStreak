<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class LeagueMember extends Model
{
    /** @use HasFactory<\Database\Factories\LeagueMemberFactory> */
    use HasFactory;

    public const RESULT_PROMOTED = 'promoted';
    public const RESULT_STAYED = 'stayed';
    public const RESULT_DEMOTED = 'demoted';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'league_id',
        'user_id',
        'weekly_steps',
        'score_reached_at',
        'final_rank',
        'previous_rank',
        'previous_rank_at',
        'result',
        'result_seen_at',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'weekly_steps' => 'integer',
            'score_reached_at' => 'datetime',
            'final_rank' => 'integer',
            'previous_rank' => 'integer',
            'previous_rank_at' => 'datetime',
            'result_seen_at' => 'datetime',
        ];
    }

    public function league(): BelongsTo
    {
        return $this->belongsTo(League::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
