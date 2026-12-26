<?php

namespace App\Http\Requests\Api\V1;

use App\Models\DeviceToken;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class RegisterDeviceTokenRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->can('create', DeviceToken::class) ?? false;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'token' => ['required', 'string', 'min:4', 'max:512'],
            'platform' => ['required', 'string', Rule::in([
                DeviceToken::PLATFORM_ANDROID,
                DeviceToken::PLATFORM_IOS,
            ])],
        ];
    }
}
