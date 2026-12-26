<?php

namespace App\Http\Requests\Api\V1;

use Illuminate\Foundation\Http\FormRequest;

class StoreWalkRequest extends FormRequest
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
            'started_at' => ['required', 'date'],
            'ended_at' => ['required', 'date', 'after:started_at'],
            'distance_m' => ['required', 'integer', 'min:0'],
            'duration_s' => ['required', 'integer', 'min:1'],
            'steps' => ['sometimes', 'nullable', 'integer', 'min:0'],
            'calories' => ['sometimes', 'nullable', 'integer', 'min:0'],
            'route' => ['required_without:polyline', 'nullable', 'array'],
            'route.*.lat' => ['required_with:route', 'numeric', 'between:-90,90'],
            'route.*.lng' => ['required_with:route', 'numeric', 'between:-180,180'],
            'route.*.t' => ['sometimes', 'nullable', 'numeric'],
            'route.*.acc' => ['sometimes', 'nullable', 'numeric', 'min:0'],
            'polyline' => ['required_without:route', 'nullable', 'string'],
        ];
    }
}
