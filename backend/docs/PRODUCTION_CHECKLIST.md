# StrideStreak Backend Production & Flutter Handoff Checklist

## 1. Required Environment Variables
Set all values explicitly in production `.env` / secret manager (never commit secrets):

| Variable | Purpose | Example / Notes |
| --- | --- | --- |
| `APP_ENV` / `APP_DEBUG` | Runtime mode | `production` / `false` |
| `APP_KEY` | Laravel encryption key | Generate with `php artisan key:generate --show` |
| `APP_URL` | Canonical HTTPS API origin | `https://api.stridestreak.app` |
| `CORS_ALLOWED_ORIGINS` | Comma-separated allowed origins | `https://app.stridestreak.app` |
| `SANCTUM_TOKEN_EXPIRATION` | Mobile token TTL (minutes) | `43200` (30 days; rotate via `POST /api/v1/auth/refresh`) |
| `DB_CONNECTION` / `DB_HOST` / `DB_PORT` / `DB_DATABASE` / `DB_USERNAME` / `DB_PASSWORD` | MySQL 8.0 primary DB | Use `utf8mb4` & TLS in managed RDS/Cloud SQL |
| `REDIS_HOST` / `REDIS_PORT` / `REDIS_PASSWORD` | Redis 7 for cache, rate limits, queues, league ZSETs, Reverb scaling | Set `maxmemory-policy noeviction` for queue safety |
| `CACHE_STORE` / `QUEUE_CONNECTION` | Production drivers | `redis` / `redis` |
| `BROADCAST_CONNECTION` | Realtime driver | `reverb` |
| `REVERB_APP_ID` / `REVERB_APP_KEY` / `REVERB_APP_SECRET` | Reverb WebSocket auth | Generate strong random secrets |
| `REVERB_HOST` / `REVERB_PORT` / `REVERB_SCHEME` | Public Reverb endpoint | `api.stridestreak.app` / `443` / `https` |
| `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` / `AWS_DEFAULT_REGION` / `AWS_BUCKET` / `AWS_URL` | S3 storage (avatars, post WebP images, private GDPR exports) | Use IAM role on AWS ECS/EKS when available |
| `FIREBASE_CREDENTIALS` | Path to Firebase Admin SDK JSON | Mount read-only at `/run/secrets/firebase-admin.json` |
| `GOOGLE_CLIENT_IDS` | Allowed Google OAuth client IDs (iOS/Android/Web) | Comma-separated client IDs |
| `MAIL_MAILER` / `MAIL_HOST` / `MAIL_PORT` / `MAIL_USERNAME` / `MAIL_PASSWORD` / `MAIL_FROM_ADDRESS` | Transactional SMTP/SES/Postmark | Required for password reset, email change, GDPR export |
| `LOG_CHANNEL` / `LOG_LEVEL` | Structured JSON logging | `json` / `info` |
| `SENTRY_LARAVEL_DSN` | Error tracking | `send_default_pii` is locked to `false` for GDPR |
| `STRIDE_SLOW_QUERY_MS` | Slow SQL log threshold | `200` |
| `STRIDE_DELETION_GRACE_DAYS` | GDPR account deletion grace window | `7` |
| `BACKUP_S3_BUCKET` / `BACKUP_RETENTION_DAYS` | Nightly MySQL backup target | Private encrypted bucket, `30` days retention |

## 2. Firebase Cloud Messaging (FCM) Setup
1. Create a Firebase project and generate a Service Account JSON key (`Project Settings -> Service Accounts -> Generate new private key`).
2. Mount the JSON file read-only into the container (e.g. `/run/secrets/firebase-admin.json`) and set `FIREBASE_CREDENTIALS=/run/secrets/firebase-admin.json`.
3. Ensure the `queue-notifications` Supervisor workers are running (`php artisan queue:work redis --queue=notifications`).
4. Invalid/unregistered FCM tokens are automatically pruned on `NotFound` / `InvalidMessage` errors in `App\Jobs\SendFcmNotification`.

## 3. S3 Bucket Policy (Public Media + Private GDPR Exports)
- **Public read-only prefixes**: `avatars/*` and `posts/*` (served via CloudFront / CDN).
- **Strictly private prefix**: `exports/*` (GDPR ZIP archives, accessed exclusively via 24-hour signed URLs; add an S3 Lifecycle rule to expire objects under `exports/` after 2 days).
- Block all public ACLs except the explicit `s3:GetObject` bucket policy on `avatars/*` and `posts/*`:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadMediaOnly",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": [
        "arn:aws:s3:::YOUR_BUCKET/avatars/*",
        "arn:aws:s3:::YOUR_BUCKET/posts/*"
      ]
    }
  ]
}
```

## 4. Reverb & Redis Configuration
- Nginx proxies `/app` and `/apps` to `127.0.0.1:8081` (`docker/nginx/default.conf`).
- Private channels authenticated via `POST /broadcasting/auth` with Sanctum Bearer token:
  - `private-users.{userId}` (`cheer.received`)
  - `private-posts.{postId}` (`post.engagement.updated`)
  - `private-leagues.{leagueId}` (`league.rank.updated`)
  - `private-challenges.{challengeId}` (`challenge.standings.updated`)
- For multi-node horizontal scaling, enable `REVERB_SCALING_ENABLED=true` backed by the shared Redis instance.

## 5. OpenAPI Docs & Flutter Client Generation
- Interactive docs served at `/docs/api` (powered by `dedoc/scramble`).
- Exported OpenAPI 3.1 schema committed at `backend/openapi.json` (regenerate after route/resource changes via `php artisan scramble:export --path=openapi.json`).
- Generate Dart/Flutter models & Dio client:
  ```bash
  openapi-generator-cli generate \
    -i backend/openapi.json \
    -g dart-dio \
    -o stride_streak/lib/generated/api
  ```

## 6. Demo Dataset for Flutter QA
Seed 200 realistic demo users (`demo001@stridestreak.app` .. `demo200@stridestreak.app`, password `StrideDemo2026!`) with 14 days of steps, streaks, follows, posts, leagues, badges, and challenges:
```bash
php artisan db:seed --class=DemoDataSeeder
```
