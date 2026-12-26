<?php

use Dedoc\Scramble\Http\Middleware\RestrictedDocsAccess;

return [
    'api_path' => 'api/v1',

    'api_domain' => null,

    'export_path' => 'openapi.json',

    'info' => [
        'version' => env('API_VERSION', '1.0.0'),
        'description' => <<<'MD'
StrideStreak Laravel 11 REST API for Flutter mobile clients.

### Authentication
Authenticate using Laravel Sanctum Bearer tokens (`Authorization: Bearer <token>`). Tokens expire after 30 days and can be rotated via `POST /api/v1/auth/refresh`.

### Standard Error Envelope
All 4xx/5xx responses return:
```json
{
  "message": "Human readable summary.",
  "code": "VALIDATION_ERROR",
  "errors": { "field": ["Reason."] }
}
```

### Cursor Pagination Envelope
```json
{
  "data": [],
  "meta": { "next_cursor": "eyJ...", "has_more": true }
}
```
MD,
    ],

    'ui' => [
        'title' => 'StrideStreak API Docs',
        'theme' => 'light',
        'hide_try_it' => false,
        'layout' => 'responsive',
    ],

    'servers' => [
        'Production' => env('APP_URL', 'https://api.stridestreak.app').'/api/v1',
    ],

    'middleware' => [
        'web',
        RestrictedDocsAccess::class,
    ],
];
