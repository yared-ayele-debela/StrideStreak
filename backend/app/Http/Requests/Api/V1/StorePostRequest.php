<?php

namespace App\Http\Requests\Api\V1;

use App\Models\Post;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StorePostRequest extends FormRequest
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
            'caption' => ['required_without:image', 'nullable', 'string', 'max:500'],
            'image' => [
                'required_without:caption',
                'nullable',
                'file',
                'mimes:jpeg,jpg,png,webp',
                'max:8192', // 8 MB
            ],
            'visibility' => [
                'sometimes',
                'string',
                Rule::in([Post::VISIBILITY_PUBLIC, Post::VISIBILITY_FOLLOWERS]),
            ],
        ];
    }
}
