<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class UpdateProfileRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    /**
     * Get the validation rules that apply to the request.
     *
     * @return array<string, \Illuminate\Contracts\Validation\ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'username' => ['sometimes', 'string', 'min:3', 'max:30', 'alpha_dash', 'unique:users,username,'.auth()->id()],
            'bio' => ['nullable', 'string', 'max:280'],
            'daily_step_goal' => ['sometimes', 'integer', 'min:1000', 'max:100000'],
            'timezone' => ['sometimes', 'timezone:all'],
        ];
    }
}
