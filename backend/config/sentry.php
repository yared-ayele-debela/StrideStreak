<?php

return [
    'dsn' => env('SENTRY_LARAVEL_DSN'),
    'release' => env('SENTRY_RELEASE', env('APP_VERSION', '1.0.0')),
    'environment' => env('SENTRY_ENVIRONMENT', env('APP_ENV', 'production')),
    'traces_sample_rate' => (float) env('SENTRY_TRACES_SAMPLE_RATE', 0.1),
    'profiles_sample_rate' => (float) env('SENTRY_PROFILES_SAMPLE_RATE', 0.0),
    'send_default_pii' => false, // GDPR: never send personal data to Sentry
];
