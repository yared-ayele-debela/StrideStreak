<?php

namespace App\Rules;

use App\Services\UsernameAvailabilityService;
use Closure;
use Illuminate\Contracts\Validation\ValidationRule;

class ValidUsername implements ValidationRule
{
    public function __construct(
        private readonly ?int $ignoreUserId = null,
    ) {}

    public function validate(string $attribute, mixed $value, Closure $fail): void
    {
        if (! is_string($value)) {
            $fail('The username must be a string.');

            return;
        }

        $result = app(UsernameAvailabilityService::class)->check($value, $this->ignoreUserId);

        if (! $result['available']) {
            $fail($result['reason'] ?? 'The selected username is invalid.');
        }
    }
}
