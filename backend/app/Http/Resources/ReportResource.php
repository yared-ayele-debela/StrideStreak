<?php

namespace App\Http\Resources;

use App\Support\UserLocalDate;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin \App\Models\Report
 */
class ReportResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'reported_user_id' => $this->reported_user_id,
            'reason' => $this->reason,
            'note' => $this->note,
            'status' => $this->status,
            'created_at' => UserLocalDate::toIso8601Utc($this->created_at),
        ];
    }
}
