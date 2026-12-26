<?php

namespace App\Http\Requests\Api\V1;

use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Http\FormRequest;

class MonthStepsRequest extends FormRequest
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
            'month' => ['sometimes', 'string', 'date_format:Y-m'],
        ];
    }

    public function resolvedMonth(): string
    {
        $month = $this->validated('month');
        if (is_string($month) && $month !== '') {
            return $month;
        }

        return CarbonImmutable::parse(UserLocalDate::forUser($this->user()))->format('Y-m');
    }
}
