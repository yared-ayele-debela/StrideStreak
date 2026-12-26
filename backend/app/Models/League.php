<?php

namespace App\Models;

use App\Casts\LocalDateCast;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class League extends Model
{
    /** @use HasFactory<\Database\Factories\LeagueFactory> */
    use HasFactory;

    public const STATUS_ACTIVE = 'active';
    public const STATUS_CLOSED = 'closed';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'tier_id',
        'tier',
        'week_start',
        'week_end',
        'status',
        'finalized',
        'group_number',
    ];

    protected static function booted(): void
    {
        // Keep tier_id and tier name synchronized whenever created via either field.
        static::saving(function (League $league): void {
            if ($league->tier_id === null && $league->tier) {
                $tierModel = LeagueTier::query()
                    ->where('key', mb_strtolower($league->tier))
                    ->first();
                if ($tierModel !== null) {
                    $league->tier_id = $tierModel->id;
                    $league->tier = $tierModel->name;
                }
            } elseif ($league->tier_id !== null && ! $league->tier) {
                $tierModel = LeagueTier::find($league->tier_id);
                if ($tierModel !== null) {
                    $league->tier = $tierModel->name;
                }
            }

            if ($league->status === self::STATUS_CLOSED) {
                $league->finalized = true;
            } elseif ($league->finalized === true) {
                $league->status = self::STATUS_CLOSED;
            }
        });
    }

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'tier_id' => 'integer',
            'week_start' => LocalDateCast::class,
            'week_end' => LocalDateCast::class,
            'finalized' => 'boolean',
            'group_number' => 'integer',
        ];
    }

    public function leagueTier(): BelongsTo
    {
        return $this->belongsTo(LeagueTier::class, 'tier_id');
    }

    public function members(): HasMany
    {
        return $this->hasMany(LeagueMember::class);
    }
}
