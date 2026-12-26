# StrideStreak Backend API (Laravel 11)

JSON-only REST API powering the **StrideStreak** Flutter mobile app. Built with **Laravel 11 (PHP 8.3)**, **MySQL 8**, **Redis**, **Sanctum**, **MinIO (S3)**, **Firebase Cloud Messaging**, **Scramble OpenAPI**, and **Pest**.

---

## Stack & Packages

- **Framework:** Laravel 11 (`php: ^8.2`, Sail PHP 8.3 runtime)
- **Database & Cache/Queues:** MySQL 8.0, Redis 7 (cache, queues, rate limiting)
- **Auth:** `laravel/sanctum` (personal access tokens), `laravel/socialite` + Google ID Token verification
- **Media:** `intervention/image` (512×512 center-crop & EXIF strip) + `league/flysystem-aws-s3-v3` (MinIO / AWS S3)
- **Push Notifications:** `kreait/laravel-firebase`
- **API Docs:** `dedoc/scramble` (auto-generated OpenAPI 3.1 docs at `/docs/api`)
- **Tests:** `pestphp/pest` + `pestphp/pest-plugin-laravel`

### Composer Commands (for fresh setup)

```bash
composer require laravel/sanctum laravel/socialite intervention/image league/flysystem-aws-s3-v3 kreait/laravel-firebase dedoc/scramble
composer require --dev laravel/sail pestphp/pest pestphp/pest-plugin-laravel --with-all-dependencies
```

---

## Local Setup (Laravel Sail / Docker Compose)

1. **Copy environment config:**
   ```bash
   cp .env.example .env
   ```

2. **Start Docker containers (`app`, `mysql`, `redis`, `minio`):**
   ```bash
   ./vendor/bin/sail up -d
   ```

3. **Generate app key & run database migrations:**
   ```bash
   ./vendor/bin/sail artisan key:generate
   ./vendor/bin/sail artisan migrate
   ```

4. **Create the MinIO S3 bucket:**
   - Open MinIO Console at `http://localhost:8900` (default credentials from `.env.example`: `sail` / `password`).
   - Create a bucket named `stridestreak` and set its access policy to public read (or use signed URLs in production).

5. **Run the Redis queue worker (for queued password reset emails & push jobs):**
   ```bash
   ./vendor/bin/sail artisan queue:work redis
   ```

6. **View OpenAPI docs:**
   - Interactive docs: `http://localhost/docs/api`
   - OpenAPI JSON spec: `http://localhost/docs/api.json`

---

## Running Tests (Pest)

```bash
./vendor/bin/pest
# or via Sail:
./vendor/bin/sail pest
```

---

## API Conventions (`/api/v1`)

- **JSON only:** `ForceJsonResponse` enforces JSON responses on every `/api/*` route.
- **Standard error envelope** (HTTP `401`, `403`, `404`, `422`, `429`, `500`):
  ```json
  {
    "message": "The given data was invalid.",
    "code": "VALIDATION_ERROR",
    "errors": {
      "username": ["This username is already taken."]
    }
  }
  ```
- **Cursor pagination envelope:**
  ```json
  {
    "data": [],
    "meta": {
      "next_cursor": "eyJpZCI6MTB9",
      "has_more": true
    }
  }
  ```
- **Timestamps & local dates:** All timestamps are returned in ISO 8601 UTC (`2026-12-20T22:00:00Z`). User-day records (daily steps, streaks) resolve the local date via `App\Support\UserLocalDate::forUser($user)` using `users.timezone`.
- **Rate limiters:**
  - `throttle:auth`: **5 requests/min** per IP + normalized email
  - `throttle:api`: **120 requests/min** per authenticated user (or IP for public utility routes)

---

## Core Foundation Endpoints (`/api/v1`)

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| `POST` | `/auth/register` | Public (`auth` throttle) | Register with `name`, `email`, `password` → `{ user, token }` |
| `POST` | `/auth/login` | Public (`auth` throttle) | Login → `{ user, token }` |
| `POST` | `/auth/google` | Public (`auth` throttle) | Verify Flutter Google `id_token`, create/link user → `{ user, token, is_new_user }` |
| `POST` | `/auth/forgot-password` | Public (`auth` throttle) | Queue password reset email |
| `POST` | `/auth/reset-password` | Public (`auth` throttle) | Reset password & revoke active tokens |
| `POST` | `/auth/logout` | Bearer | Revoke current Sanctum token |
| `POST` | `/auth/logout-all` | Bearer | Revoke all Sanctum tokens |
| `GET` | `/usernames/check?username=` | Public (`api` throttle) | Validate format (3–20 `[a-z0-9_]`), reserved words & uniqueness |
| `GET` | `/me` | Bearer | Current authenticated user resource |
| `PATCH` | `/me` | Bearer | Update `name`, `bio` (≤160), `daily_goal` (1000–50000), `timezone`, `username`, `is_private` |
| `POST` | `/me/avatar` | Bearer | Multipart `avatar` (`jpeg/png/webp`, ≤5 MB), 512×512 resize, EXIF stripped, stored on S3 under `avatars/{user_id}/`, deletes old object |
| `POST` | `/me/onboarding/complete` | Bearer | Requires `username` and `daily_goal`, sets `onboarding_completed_at` |
| `POST` | `/devices` | Bearer | Register/update FCM `token` + `platform` (`android`/`ios`) |
| `DELETE` | `/devices/{token}` | Bearer | Delete own FCM device token (enforced via `DeviceTokenPolicy`) |

---

## Folder Structure

```text
app/
├── Actions/          # Focused single-purpose use cases (Auth, Profile)
├── Events/           # Domain events (UserRegistered, LeagueRankUpdated)
├── Http/
│   ├── Controllers/Api/V1/
│   ├── Middleware/   # ForceJsonResponse, UpdateLastSeenAt
│   ├── Requests/Api/V1/
│   └── Resources/    # UserResource, DeviceTokenResource, DailyStepResource
├── Jobs/             # Queued jobs (FCM notifications, leagues, challenges)
├── Listeners/        # Event listeners
├── Models/           # User, DeviceToken, DailyStep, Streak, League, Challenge
├── Notifications/    # QueuedResetPasswordNotification
├── Policies/         # UserPolicy, DeviceTokenPolicy, ChallengePolicy
├── Rules/            # ValidUsername
├── Services/         # AvatarService, GoogleIdTokenVerifier, UsernameAvailabilityService, ...
└── Support/          # ApiResponse, UserLocalDate
```
