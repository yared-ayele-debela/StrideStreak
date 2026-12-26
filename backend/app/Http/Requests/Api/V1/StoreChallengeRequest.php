<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Challenge;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreChallengeRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'min:2', 'max:80'],
            'type' => ['sometimes', 'string', Rule::in(Challenge::TYPES)],
            'duration_days' => ['required', 'integer', Rule::in(Challenge::DURATIONS)],
            'friend_ids' => ['required', 'array', 'min:1', 'max:9'],
            'friend_ids.*' => ['integer', 'distinct', 'exists:users,id'],
            'start_date' => ['sometimes', 'nullable', 'date_format:Y-m-d', 'after_or_equal:today'],
        ];
    }
}
