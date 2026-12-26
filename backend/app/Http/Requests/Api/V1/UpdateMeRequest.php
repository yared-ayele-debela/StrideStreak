<?php

namespace App\Http\Requests\Api\V1;

use App\Rules\ValidUsername;
use Illuminate\Foundation\Http\FormRequest;

class UpdateMeRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->can('update', $this->user()) ?? false;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'name' => ['sometimes', 'string', 'min:1', 'max:80'],
            'username' => ['sometimes', 'string', new ValidUsername(ignoreUserId: $this->user()?->id)],
            'bio' => ['sometimes', 'nullable', 'string', 'max:160'],
            'daily_goal' => ['sometimes', 'integer', 'min:1000', 'max:50000'],
            'timezone' => ['sometimes', 'string', 'timezone:all'],
            'is_private' => ['sometimes', 'boolean'],
        ];
    }
}
