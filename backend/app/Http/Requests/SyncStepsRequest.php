<?php

namespace App\Http\Requests;

use App\Models\DailyStep;
use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

/**
 * Validates step sync requests (single day object or up to 7-day backfill array).
 * Enforces user-timezone date bounds: no future dates and no dates older than 7 days.
 */
class SyncStepsRequest extends FormRequest
{
    public const MAX_BACKFILL_DAYS = 7;

    private bool $isBatchPayload = false;

    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    public function isBatchPayload(): bool
    {
        return $this->isBatchPayload;
    }

    protected function prepareForValidation(): void
    {
        $raw = $this->all();

        // Support:
        //  1) Top-level JSON array: [ { date, total_steps, ... }, ... ]
        //  2) Wrapped array: { days: [ { date, total_steps, ... }, ... ] }
        //  3) Single-day object: { date, total_steps (or steps), ... }
        if (array_is_list($raw) && $raw !== []) {
            $this->isBatchPayload = true;
            $days = $raw;
        } elseif (isset($raw['days']) && is_array($raw['days'])) {
            $this->isBatchPayload = true;
            $days = $raw['days'];
        } else {
            $this->isBatchPayload = false;
            $days = [$raw];
        }

        $normalized = array_map(function (mixed $item): mixed {
            if (! is_array($item)) {
                return $item;
            }

            // Accept `total_steps` (preferred) or legacy `steps`.
            if (! array_key_exists('total_steps', $item) && array_key_exists('steps', $item)) {
                $item['total_steps'] = $item['steps'];
            }

            return $item;
        }, $days);

        $this->replace(['days' => $normalized]);
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'days' => ['required', 'array', 'min:1', 'max:'.self::MAX_BACKFILL_DAYS],
            'days.*.date' => ['required', 'date_format:Y-m-d'],
            'days.*.total_steps' => ['required', 'integer', 'min:0', 'max:1000000'],
            'days.*.distance_m' => ['sometimes', 'nullable', 'integer', 'min:0', 'max:500000'],
            'days.*.calories' => ['sometimes', 'nullable', 'integer', 'min:0', 'max:50000'],
            'days.*.active_minutes' => ['sometimes', 'nullable', 'integer', 'min:0', 'max:1440'],
            'days.*.source' => ['sometimes', 'string', Rule::in(DailyStep::ALLOWED_SOURCES)],
            'days.*.is_manual' => ['sometimes', 'boolean'],
            'days.*.is_correction' => ['sometimes', 'boolean'],
            'days.*.hourly' => ['sometimes', 'array', 'max:24'],
            'days.*.hourly.*.hour' => ['required', 'integer', 'min:0', 'max:23'],
            'days.*.hourly.*.steps' => ['required', 'integer', 'min:0', 'max:1000000'],
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator): void {
            $user = $this->user();
            if ($user === null) {
                return;
            }

            $userToday = CarbonImmutable::parse(UserLocalDate::forUser($user))->startOfDay();
            $oldestAllowed = $userToday->subDays(self::MAX_BACKFILL_DAYS);
            $days = $this->input('days', []);

            if (! is_array($days)) {
                return;
            }

            foreach ($days as $index => $entry) {
                if (! is_array($entry) || empty($entry['date']) || ! is_string($entry['date'])) {
                    continue;
                }

                $parsed = CarbonImmutable::createFromFormat('!Y-m-d', $entry['date']);
                if ($parsed === false || $parsed->format('Y-m-d') !== $entry['date']) {
                    continue;
                }

                $field = $this->isBatchPayload ? "days.{$index}.date" : 'date';

                if ($parsed->gt($userToday)) {
                    $validator->errors()->add(
                        $field,
                        "The date {$entry['date']} cannot be in the future for your timezone ({$user->timezone}).",
                    );
                } elseif ($parsed->lt($oldestAllowed)) {
                    $validator->errors()->add(
                        $field,
                        "The date {$entry['date']} is older than the 7-day backfill window.",
                    );
                }

                // Ensure hourly buckets are unique per day (not across all days).
                if (isset($entry['hourly']) && is_array($entry['hourly'])) {
                    $seenHours = [];
                    foreach ($entry['hourly'] as $hourIdx => $bucket) {
                        if (! is_array($bucket) || ! isset($bucket['hour']) || ! is_numeric($bucket['hour'])) {
                            continue;
                        }
                        $hour = (int) $bucket['hour'];
                        if (isset($seenHours[$hour])) {
                            $hourField = $this->isBatchPayload
                                ? "days.{$index}.hourly.{$hourIdx}.hour"
                                : "hourly.{$hourIdx}.hour";
                            $validator->errors()->add(
                                $hourField,
                                "Duplicate hour {$hour} for date {$entry['date']}.",
                            );
                        }
                        $seenHours[$hour] = true;
                    }
                }
            }
        });
    }

    /**
     * Return validated day entries ready for StepService::sync().
     *
     * @return list<array<string, mixed>>
     */
    public function entries(): array
    {
        return array_values($this->validated('days', []));
    }
}
