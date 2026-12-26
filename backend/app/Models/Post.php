<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Facades\Storage;

class Post extends Model
{
    /** @use HasFactory<\Database\Factories\PostFactory> */
    use HasFactory;

    public const TYPE_MANUAL = 'manual';
    public const TYPE_MILESTONE = 'milestone';
    public const TYPE_BADGE = 'badge';
    public const TYPE_WALK = 'walk';

    public const VISIBILITY_PUBLIC = 'public';
    public const VISIBILITY_FOLLOWERS = 'followers';

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'type',
        'caption',
        'image_path',
        'streak_days',
        'meta',
        'visibility',
        'likes_count',
        'comments_count',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'streak_days' => 'integer',
            'meta' => 'array',
            'likes_count' => 'integer',
            'comments_count' => 'integer',
        ];
    }

    public function resolvedImageUrl(): ?string
    {
        if (! $this->image_path) {
            return null;
        }

        return Storage::disk('s3')->url($this->image_path);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function likes(): HasMany
    {
        return $this->hasMany(Like::class);
    }

    public function comments(): HasMany
    {
        return $this->hasMany(Comment::class);
    }

    public function topLevelComments(): HasMany
    {
        return $this->hasMany(Comment::class)->whereNull('parent_id');
    }
}
