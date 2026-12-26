#!/usr/bin/env bash
set -euo pipefail

cd /var/www/html

# Cache Laravel config, routes, and events on startup for production throughput.
if [ "${APP_ENV:-production}" = "production" ]; then
    php artisan config:cache
    php artisan route:cache
    php artisan event:cache
fi

if [ "${RUN_MIGRATIONS_ON_BOOT:-false}" = "true" ]; then
    php artisan migrate --force --no-interaction
fi

exec "$@"
