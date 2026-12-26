<?php

namespace App\Http\Requests\Api\V1;

use App\Rules\ValidUsername;
use Illuminate\Foundation\Http\FormRequest;

class CompleteOnboardingRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->can('completeOnboarding', $this->user()) ?? false;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'username' => ['required', 'string', new ValidUsername(ignoreUserId: $this->user()?->id)],
            'daily_goal' => ['required', 'integer', 'min:1000', 'max:50000'],
            'timezone' => ['sometimes', 'string', 'timezone:all'],
            'bio' => ['sometimes', 'nullable', 'string', 'max:160'],
        ];
    }
}
