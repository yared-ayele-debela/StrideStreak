<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Walk extends Model
{
    use HasFactory;

    /**
     * @var list<string>
     */
    protected $fillable = [
        'user_id',
        'started_at',
        'ended_at',
        'distance_m',
        'duration_s',
        'avg_pace_s_per_km',
        'steps',
        'calories',
        'route_polyline',
        'preview_polyline',
        'start_lat',
        'start_lng',
        'bbox',
        'is_valid',
        'invalid_reason',
    ];

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'started_at' => 'datetime',
            'ended_at' => 'datetime',
            'distance_m' => 'integer',
            'duration_s' => 'integer',
            'avg_pace_s_per_km' => 'integer',
            'steps' => 'integer',
            'calories' => 'integer',
            'start_lat' => 'float',
            'start_lng' => 'float',
            'bbox' => 'array',
            'is_valid' => 'boolean',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
