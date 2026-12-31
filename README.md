<p align="center">
  <img src="stride_streak/docs/Logo.png" alt="StrideStreak Logo" width="140" />
</p>

<h1 align="center">StrideStreak</h1>

<p align="center">
  <strong>Gamified social walking &amp; daily step-streak platform built with Flutter and Laravel 11.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.35+-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.9+-0175C2?logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/Laravel-11-FF2D20?logo=laravel&logoColor=white" alt="Laravel 11" />
  <img src="https://img.shields.io/badge/PHP-8.2+-777BB4?logo=php&logoColor=white" alt="PHP 8.2+" />
  <img src="https://img.shields.io/badge/MySQL-8.0-4479A1?logo=mysql&logoColor=white" alt="MySQL 8" />
  <img src="https://img.shields.io/badge/Redis-7-DC382D?logo=redis&logoColor=white" alt="Redis 7" />
  <img src="https://img.shields.io/badge/OpenAPI-3.1-6BA539?logo=openapiinitiative&logoColor=white" alt="OpenAPI 3.1" />
  <img src="https://img.shields.io/badge/Tests-Pest%20%26%20Flutter-58CC02" alt="Tests Passing" />
</p>

---

## Overview

**StrideStreak** combines daily step tracking, Duolingo-style streak & league gamification, live GPS walk recording, and a privacy-aware social feed in a production-ready monorepo:

- **`stride_streak/`** — Cross-platform Flutter app (Android, iOS, Web, Desktop) with Riverpod state management, Drift SQLite stale-while-revalidate caching, offline step sync queue with exponential backoff, 90-minute Workmanager background sync, and Crashlytics/Sentry observability.
- **`backend/`** — High-throughput Laravel 11 JSON REST API with Sanctum authentication, Redis caching & sorted-set leaderboards, Laravel Reverb real-time WebSockets, Firebase Cloud Messaging (FCM), S3 media storage, Scramble OpenAPI 3.1 docs, and full GDPR compliance.

---

## Screenshots

### Core Experience, Streaks & GPS Walks

<table>
  <tr>
    <td align="center"><strong>Sign Up &amp; Auth</strong><br/><img src="stride_streak/docs/screenshots/01_auth_signup.jpg" alt="Sign Up and Auth" width="200" /></td>
    <td align="center"><strong>Home Dashboard</strong><br/><img src="stride_streak/docs/screenshots/02_home_dashboard.jpg" alt="Home Dashboard" width="200" /></td>
    <td align="center"><strong>Streak Details</strong><br/><img src="stride_streak/docs/screenshots/03_streak_details.jpg" alt="Streak Details" width="200" /></td>
    <td align="center"><strong>Start a Walk</strong><br/><img src="stride_streak/docs/screenshots/04_start_walk.jpg" alt="Start a Walk" width="200" /></td>
  </tr>
  <tr>
    <td align="center"><strong>Live GPS Recording</strong><br/><img src="stride_streak/docs/screenshots/05_walk_recording.jpg" alt="Live GPS Walk Recording" width="200" /></td>
    <td align="center"><strong>Location Access</strong><br/><img src="stride_streak/docs/screenshots/06_location_permission.jpg" alt="Location Permission" width="200" /></td>
    <td align="center"><strong>Social Feed</strong><br/><img src="stride_streak/docs/screenshots/07_social_feed.jpg" alt="Social Feed" width="200" /></td>
    <td align="center"><strong>Post Detail &amp; Comments</strong><br/><img src="stride_streak/docs/screenshots/08_post_detail.jpg" alt="Post Detail and Comments" width="200" /></td>
  </tr>
</table>

### Social Creation, Leaderboards, Profile & Settings

<table>
  <tr>
    <td align="center"><strong>Create Post</strong><br/><img src="stride_streak/docs/screenshots/09_create_post.jpg" alt="Create Post" width="200" /></td>
    <td align="center"><strong>Friends Leaderboard</strong><br/><img src="stride_streak/docs/screenshots/10_leaderboard_friends.jpg" alt="Friends Leaderboard" width="200" /></td>
    <td align="center"><strong>Profile &amp; Badges</strong><br/><img src="stride_streak/docs/screenshots/11_profile.jpg" alt="Profile and Badges" width="200" /></td>
    <td align="center"><strong>Share Streak Card</strong><br/><img src="stride_streak/docs/screenshots/12_share_streak_card.jpg" alt="Share Streak Card" width="200" /></td>
  </tr>
  <tr>
    <td align="center"><strong>Settings</strong><br/><img src="stride_streak/docs/screenshots/13_settings.jpg" alt="Settings" width="200" /></td>
    <td></td>
    <td></td>
    <td></td>
  </tr>
</table>

---

## Key Features

### Daily Steps, Streaks & Anti-Cheat Validation
- Monotonic daily step synchronization with server-side validation (`is_validated`) and user-timezone local date resolution.
- Automatic streak calculation, streak milestones (`7`, `30`, `100`, `365` days), streak-at-risk reminders, and offline step buffering with Workmanager background flushing.

### Social Graph, Privacy & Moderation
- Public & private accounts with instant follows or pending follow requests (switching private → public auto-accepts pending requests).
- Full bidirectional blocking that removes follows and hides blocked users across search, feeds, comments, leaderboards, and profiles.
- Indexed prefix user search, suggested friends, recent search history, and user reporting.

### Feed, Posts, Likes & Nested Comments
- Manual photo posts (WebP re-encoding, 1080px resize, EXIF/GPS stripping), auto-generated milestone/badge posts, and GPS walk recap cards.
- **Following** and **Discover** feeds (age-decayed engagement ranking) with cursor pagination, one-level comment replies, real-time Reverb updates, and pluggable profanity/spam filtering.

### Duolingo-Style Weekly Leagues & Leaderboards
- Five tiers (**Bronze → Silver → Gold → Platinum → Diamond**) running Monday 00:00 UTC to Sunday 23:59 UTC.
- Redis sorted sets (`ZSET`) for sub-millisecond ranking, throttled Reverb live rank updates, shadow exclusion for flagged accounts, and an idempotent chunked weekly closing job with end-of-week promotion/demotion dialogs.
- Friends and cached Global top-100 leaderboards.

### Head-to-Head & Group Challenges
- 3-, 7-, and 14-day duel and group step challenges (up to 10 participants) counting only validated steps within the active window.
- Day-by-day breakdown charts, real-time Reverb standings, WhatsApp-friendly deep links (`/c/{code}` + `stridestreak://challenge/{id}`), 48-hour invite expiration, and automated hourly completion.

### Cheers, Notifications & Central Push Engine
- One-tap daily cheers (`clap`, `fire`, `muscle`, `heart`) with live Reverb badge updates and "Friends Walking Now" presence.
- Unified `NotificationService` with 2-minute debounced push batching (*"Sara and 4 others cheered your 15-day streak!"*), per-category user preferences, quiet/reminder schedules, daily push caps, and automatic invalid FCM token cleanup.

### GPS Walk Tracking
- Live GPS recording with interactive OpenStreetMap (`flutter_map`) route rendering and route thumbnail previews.
- Server-side Haversine distance recomputation (±10% tolerance), speed/teleport/accuracy validation, Ramer-Douglas-Peucker simplification (~5 m tolerance), and automatic 200 m start/end privacy-zone trimming for non-followers.

### Badges & GDPR Account Management
- Data-driven achievements (`BadgeService`) awarded once under concurrency (`insertOrIgnore`) with progress tracking and unlock celebrations.
- EU/GDPR-ready account management: session listing & revocation, email/password changes, legal version consent tracking, async S3 ZIP data export (24-hour signed URL), and 7-day grace-period account deletion with full S3/DB cascade.

---

## Architecture

```mermaid
flowchart LR
    subgraph Mobile["Flutter App (stride_streak/)"]
        UI["Screens & Widgets\n(Riverpod + GoRouter)"]
        Cache["Drift SQLite\n(SWR Cache + Offline Sync Queue)"]
        BG["Workmanager\n(90-min Background Sync)"]
        Obs["Sentry & Crashlytics\n+ Error Boundaries"]
        UI <--> Cache
        BG --> Cache
    end

    subgraph API["Laravel 11 Backend (backend/)"]
        HTTP["Nginx + PHP-FPM / Octane\n(Sanctum + Rate Limiters)"]
        Reverb["Laravel Reverb\n(Private WebSocket Channels)"]
        Workers["Supervisor Queue Workers\n(default | notifications | long)"]
        Cron["Laravel Scheduler\n(Leagues, Challenges, Backups)"]
    end

    subgraph Data["Infrastructure"]
        MySQL[("MySQL 8\n(Indexed Relational Store)")]
        Redis[("Redis 7\n(Cache, Queues, League ZSETs)")]
        S3[("AWS S3 / MinIO\n(Avatars, Posts, GDPR Exports)")]
        FCM["Firebase Cloud Messaging"]
    end

    UI <-->|HTTPS JSON /api/v1| HTTP
    UI <-->|WSS| Reverb
    BG -->|POST /steps/sync| HTTP
    HTTP <--> MySQL
    HTTP <--> Redis
    HTTP <--> S3
    Workers <--> Redis
    Workers --> MySQL
    Workers --> S3
    Workers --> FCM
    Cron --> Workers
```

---

## Repository Structure

```text
StrideStreak/
├── .github/
│   └── workflows/
│       └── backend-ci.yml          # Pint, PHPStan (level 6+), Pest (MySQL + Redis)
├── backend/                        # Laravel 11 API
│   ├── app/                        # Controllers, Services, Models, Jobs, Events, Policies
│   ├── database/                   # Migrations, Factories, Seeders (incl. DemoDataSeeder)
│   ├── docker/                     # Production PHP-FPM + Nginx, Supervisor, Cron, Backups
│   ├── docs/
│   │   ├── PRODUCTION_CHECKLIST.md # Env vars, Firebase, S3 policy, Reverb/Redis guide
│   │   └── BACKUP_AND_RESTORE.md   # Nightly S3 mysqldump & recovery playbook
│   ├── loadtests/
│   │   ├── k6-steps-and-home.js    # k6 load test for POST /steps/sync & GET /home
│   │   └── BOTTLENECKS_REPORT.md   # Query EXPLAIN & load test bottleneck analysis
│   ├── docker-compose.prod.yml     # Production multi-service stack
│   ├── openapi.json                # Exported OpenAPI 3.1 schema for client generation
│   └── phpstan.neon                # Static analysis configuration
└── stride_streak/                  # Flutter Application
    ├── assets/images/logo.png      # App logo asset
    ├── docs/
    │   ├── Logo.png                # Source 2048×2048 app logo
    │   └── screenshots/            # App screenshots used in READMEs
    ├── lib/
    │   ├── core/
    │   │   ├── cache/              # Drift SQLite database & StaleWhileRevalidateCache
    │   │   ├── observability/      # Sentry & Firebase Crashlytics wiring
    │   │   ├── sync/               # OfflineStepSyncQueue & Workmanager scheduler
    │   │   ├── theme/              # Design tokens, colors, typography
    │   │   └── widgets/            # Shared UI, AvatarView, AppErrorBoundary, RetryErrorView
    │   └── features/               # auth, home, streak, feed, leaderboard, challenges,
    │                               # cheers, notifications, walks, search, profile, settings, share
    └── test/                       # Widget, unit, cache, and offline-queue tests
```

---

## Tech Stack

| Layer | Technologies |
|---|---|
| **Mobile App** | Flutter (`3.35+`), Dart (`3.9+`), Riverpod `3`, GoRouter, Dio, Drift SQLite, `cached_network_image`, `workmanager`, `flutter_map` + `geolocator`, `health`, `fl_chart`, `sentry_flutter`, `firebase_crashlytics`, `firebase_messaging` |
| **Backend API** | Laravel `11`, PHP `8.2+`, Sanctum, Socialite, Laravel Reverb, Intervention Image v4, `kreait/laravel-firebase`, `dedoc/scramble`, AWS S3 Flysystem |
| **Data & Messaging** | MySQL `8.0`, Redis `7` (cache, sorted sets, queues, rate limiting), MinIO / AWS S3 |
| **Quality & DevOps** | Pest `3`, Laravel Pint, PHPStan (Level 6+), Flutter Test, k6 Load Testing, Docker + Supervisor, GitHub Actions |

---

## Quick Start

### Prerequisites
- **Backend:** Docker & Docker Compose (recommended) or PHP 8.2+, Composer, MySQL 8, Redis 7
- **Mobile:** Flutter SDK 3.35+ (Dart 3.9+)

### 1. Run the Backend API

```bash
cd backend
cp .env.example .env
composer install
```

Using **Laravel Sail (Docker)**:
```bash
./vendor/bin/sail up -d
./vendor/bin/sail artisan key:generate
./vendor/bin/sail artisan migrate --seed
```

Optionally seed 200 realistic demo users (steps, streaks, posts, follows, leagues, challenges) for Flutter QA:
```bash
./vendor/bin/sail artisan db:seed --class=DemoDataSeeder
```

Start queue workers and Reverb WebSockets:
```bash
./vendor/bin/sail artisan queue:work redis --queue=default,notifications,long
./vendor/bin/sail artisan reverb:start
```

- **Health check:** `GET http://localhost/health`
- **Interactive OpenAPI docs:** `http://localhost/docs/api`
- **Exported OpenAPI spec:** [`backend/openapi.json`](backend/openapi.json)

### 2. Run the Flutter App

```bash
cd stride_streak
flutter pub get
flutter run
```

To enable Sentry error reporting in release/staging builds:
```bash
flutter run --release \
  --dart-define=SENTRY_DSN=https://your-key@o0.ingest.sentry.io/0 \
  --dart-define=APP_ENV=production
```

---

## Testing & Verification

### Backend (Pest, Pint, PHPStan)
```bash
cd backend
./vendor/bin/pest               # 78 feature & unit tests (1,023 assertions, N+1 lazy-loading guards)
./vendor/bin/pint --test        # Code style check
./vendor/bin/phpstan analyse    # Static analysis
```

### Flutter (Analyzer & Tests)
```bash
cd stride_streak
flutter analyze                 # Static analysis (0 issues)
flutter test                    # 25 widget, feature, Drift SWR cache & offline-queue tests
```

### Load Testing (k6)
```bash
cd backend
BASE_URL=http://localhost AUTH_TOKEN=<sanctum-token> k6 run loadtests/k6-steps-and-home.js
```

---

## Production & Operations

| Resource | Description |
|---|---|
| [`backend/docker-compose.prod.yml`](backend/docker-compose.prod.yml) | Production Docker Compose (PHP-FPM + Nginx, Supervisor queues, Reverb, Scheduler, MySQL, Redis) |
| [`backend/docs/PRODUCTION_CHECKLIST.md`](backend/docs/PRODUCTION_CHECKLIST.md) | Environment variables, Firebase/FCM setup, S3 bucket policy, Reverb & Redis hardening |
| [`backend/docs/BACKUP_AND_RESTORE.md`](backend/docs/BACKUP_AND_RESTORE.md) | Automated nightly `mysqldump` to S3 with retention & restore runbook |
| [`backend/loadtests/BOTTLENECKS_REPORT.md`](backend/loadtests/BOTTLENECKS_REPORT.md) | `EXPLAIN` index audit, caching strategy, and load-test bottleneck report |
| [`.github/workflows/backend-ci.yml`](.github/workflows/backend-ci.yml) | Automated CI pipeline running Pint, PHPStan, and Pest against MySQL & Redis |

---

## License

This project is proprietary / private unless otherwise specified by the repository owner. See [`backend/composer.json`](backend/composer.json) and [`stride_streak/pubspec.yaml`](stride_streak/pubspec.yaml) for third-party dependency licenses.
