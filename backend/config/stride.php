<?php

return [
    'anti_cheat' => [
        // Primary anti-cheat thresholds
        'max_steps_per_hour' => (int) env('STRIDE_MAX_STEPS_PER_HOUR', 12000),
        'max_steps_per_day' => (int) env('STRIDE_MAX_STEPS_PER_DAY', 60000),
        'max_daily_increase_ratio' => (float) env('STRIDE_MAX_DAILY_INCREASE_RATIO', 4.0),
        'min_jump_steps' => (int) env('STRIDE_MIN_JUMP_STEPS', 35000),
        'min_history_days_for_jump' => (int) env('STRIDE_MIN_HISTORY_DAYS_FOR_JUMP', 7),
        'uniform_pattern_tolerance' => (float) env('STRIDE_UNIFORM_PATTERN_TOLERANCE', 0.05),
        'uniform_pattern_minimum_steps' => (int) env('STRIDE_UNIFORM_MIN_STEPS', 100),
        'uniform_pattern_minimum_buckets' => (int) env('STRIDE_UNIFORM_MIN_BUCKETS', 6),
        'flags_before_exclusion' => (int) env('STRIDE_FLAGS_BEFORE_EXCLUSION', 3),
        'exclusion_window_days' => (int) env('STRIDE_EXCLUSION_WINDOW_DAYS', 30),
        'future_clock_skew_minutes' => (int) env('STRIDE_FUTURE_CLOCK_SKEW_MINUTES', 15),

        // Legacy aliases preserved for backward compatibility
        'uniform_pattern_max_cv' => (float) env('STRIDE_UNIFORM_PATTERN_TOLERANCE', 0.05),
        'shadow_exclusion_flag_count' => (int) env('STRIDE_FLAGS_BEFORE_EXCLUSION', 3),
        'shadow_exclusion_window_days' => (int) env('STRIDE_EXCLUSION_WINDOW_DAYS', 30),
    ],

    'moderation' => [
        'blocked_words' => [
            'spamword',
            'scamlink',
            'buyfollowers',
            'fakespam',
            'profanitytest',
        ],
    ],

    'gdpr' => [
        'deletion_grace_days' => (int) env('STRIDE_DELETION_GRACE_DAYS', 7),
    ],

    'legal' => [
        'terms_version' => env('STRIDE_TERMS_VERSION', '1.0.0'),
        'privacy_version' => env('STRIDE_PRIVACY_VERSION', '1.0.0'),
        'min_supported_version' => env('STRIDE_MIN_SUPPORTED_VERSION', '1.0.0'),
        'effective_date' => env('STRIDE_LEGAL_EFFECTIVE_DATE', '2026-01-01'),
        'terms_url' => env('STRIDE_TERMS_URL', 'https://stridestreak.app/legal/terms'),
        'privacy_url' => env('STRIDE_PRIVACY_URL', 'https://stridestreak.app/legal/privacy'),
    ],
];
