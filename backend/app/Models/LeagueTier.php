<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class LeagueTier extends Model
{
    public const KEY_BRONZE = 'bronze';
    public const KEY_SILVER = 'silver';
    public const KEY_GOLD = 'gold';
    public const KEY_PLATINUM = 'platinum';
    public const KEY_DIAMOND = 'diamond';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'key',
        'name',
        'rank_order',
        'promote_count',
        'demote_count',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'rank_order' => 'integer',
            'promote_count' => 'integer',
            'demote_count' => 'integer',
        ];
    }

    public static function bronze(): self
    {
        return self::query()->where('key', self::KEY_BRONZE)->firstOrFail();
    }

    public static function byKeyOrName(string $value): self
    {
        $normalized = mb_strtolower(trim($value));

        return self::query()->where('key', $normalized)->firstOrFail();
    }

    public function isTopTier(): bool
    {
        return $this->key === self::KEY_DIAMOND;
    }

    public function isBottomTier(): bool
    {
        return $this->key === self::KEY_BRONZE;
    }

    public function nextTier(): self
    {
        return self::query()
            ->where('rank_order', '>', $this->rank_order)
            ->orderBy('rank_order')
            ->first() ?? $this;
    }

    public function previousTier(): self
    {
        return self::query()
            ->where('rank_order', '<', $this->rank_order)
            ->orderByDesc('rank_order')
            ->first() ?? $this;
    }

    public function leagues(): HasMany
    {
        return $this->hasMany(League::class, 'tier_id');
    }
}
