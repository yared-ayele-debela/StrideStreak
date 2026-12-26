# syntax=docker/dockerfile:1.7
# Multi-stage production Dockerfile for StrideStreak Laravel 11 API
# Serves PHP-FPM + Nginx + Supervisor (queue workers, Reverb WebSockets, scheduler)

FROM composer:2.8 AS vendor
WORKDIR /app
COPY composer.json composer.lock ./
RUN composer install \
    --no-dev \
    --no-interaction \
    --no-progress \
    --no-scripts \
    --prefer-dist \
    --optimize-autoloader

FROM php:8.3-fpm-alpine AS production

# System dependencies: Nginx, Supervisor, GD (JPEG/PNG/WebP), Zip, MySQL client for backups, Redis
RUN apk add --no-cache \
    bash \
    curl \
    nginx \
    supervisor \
    mysql-client \
    aws-cli \
    libzip-dev \
    libpng-dev \
    libjpeg-turbo-dev \
    libwebp-dev \
    freetype-dev \
    icu-dev \
    oniguruma-dev \
    $PHPIZE_DEPS \
    && docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp \
    && docker-php-ext-install -j$(nproc) \
        pdo_mysql \
        mbstring \
        bcmath \
        pcntl \
        intl \
        zip \
        gd \
        opcache \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && apk del $PHPIZE_DEPS \
    && rm -rf /tmp/pear /var/cache/apk/*

WORKDIR /var/www/html

# Copy application source and optimized vendor directory
COPY --chown=www-data:www-data . /var/www/html
COPY --from=vendor --chown=www-data:www-data /app/vendor /var/www/html/vendor

# Production PHP, Nginx, and Supervisor configuration
COPY docker/php/php-prod.ini /usr/local/etc/php/conf.d/99-stridestreak.ini
COPY docker/nginx/default.conf /etc/nginx/http.d/default.conf
COPY docker/supervisor/supervisord.conf /etc/supervisor/conf.d/supervisord.conf
COPY docker/scripts/entrypoint.sh /usr/local/bin/entrypoint.sh
COPY docker/scripts/backup-mysql-to-s3.sh /usr/local/bin/backup-mysql-to-s3.sh

RUN chmod +x /usr/local/bin/entrypoint.sh /usr/local/bin/backup-mysql-to-s3.sh \
    && mkdir -p /var/www/html/storage/logs /var/www/html/storage/framework/cache \
                /var/www/html/storage/framework/sessions /var/www/html/storage/framework/views \
                /var/www/html/bootstrap/cache /run/nginx /var/log/supervisor \
    && chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache

EXPOSE 8080 8081

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
    CMD curl -fsS http://127.0.0.1:8080/health || exit 1

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["/usr/bin/supervisord", "-c", "/etc/supervisor/conf.d/supervisord.conf"]
