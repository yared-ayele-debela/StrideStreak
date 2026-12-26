<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class StoreRecentSearchRequest extends FormRequest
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
            'searched_user_id' => ['required_without:query', 'nullable', 'integer', 'exists:users,id'],
            'query' => ['required_without:searched_user_id', 'nullable', 'string', 'min:1', 'max:80'],
        ];
    }
}
