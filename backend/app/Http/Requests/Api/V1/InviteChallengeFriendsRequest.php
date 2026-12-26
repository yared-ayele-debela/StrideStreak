<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class InviteChallengeFriendsRequest extends FormRequest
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
            'friend_ids' => ['required', 'array', 'min:1', 'max:9'],
            'friend_ids.*' => ['integer', 'distinct', 'exists:users,id'],
        ];
    }
}
