<p align="center">
  <img src="docs/Logo.png" alt="StrideStreak Logo" width="120" />
</p>

# StrideStreak Mobile App (Flutter)

Cross-platform Flutter client for **StrideStreak**, built with **Riverpod**, **GoRouter**, **Drift SQLite**, **Workmanager**, **flutter_map**, **Sentry**, and **Firebase Crashlytics**.

> For full platform architecture, Laravel 11 backend setup, and DevOps documentation, see the root [`README.md`](../README.md).

---

## Screenshots

<table>
  <tr>
    <td align="center"><strong>Sign Up &amp; Auth</strong><br/><img src="docs/screenshots/01_auth_signup.jpg" alt="Sign Up and Auth" width="200" /></td>
    <td align="center"><strong>Home Dashboard</strong><br/><img src="docs/screenshots/02_home_dashboard.jpg" alt="Home Dashboard" width="200" /></td>
    <td align="center"><strong>Streak Details</strong><br/><img src="docs/screenshots/03_streak_details.jpg" alt="Streak Details" width="200" /></td>
    <td align="center"><strong>Start a Walk</strong><br/><img src="docs/screenshots/04_start_walk.jpg" alt="Start a Walk" width="200" /></td>
  </tr>
  <tr>
    <td align="center"><strong>Live GPS Recording</strong><br/><img src="docs/screenshots/05_walk_recording.jpg" alt="Live GPS Walk Recording" width="200" /></td>
    <td align="center"><strong>Location Access</strong><br/><img src="docs/screenshots/06_location_permission.jpg" alt="Location Permission" width="200" /></td>
    <td align="center"><strong>Social Feed</strong><br/><img src="docs/screenshots/07_social_feed.jpg" alt="Social Feed" width="200" /></td>
    <td align="center"><strong>Post Detail &amp; Comments</strong><br/><img src="docs/screenshots/08_post_detail.jpg" alt="Post Detail and Comments" width="200" /></td>
  </tr>
  <tr>
    <td align="center"><strong>Create Post</strong><br/><img src="docs/screenshots/09_create_post.jpg" alt="Create Post" width="200" /></td>
    <td align="center"><strong>Friends Leaderboard</strong><br/><img src="docs/screenshots/10_leaderboard_friends.jpg" alt="Friends Leaderboard" width="200" /></td>
    <td align="center"><strong>Profile &amp; Badges</strong><br/><img src="docs/screenshots/11_profile.jpg" alt="Profile and Badges" width="200" /></td>
    <td align="center"><strong>Share Streak Card</strong><br/><img src="docs/screenshots/12_share_streak_card.jpg" alt="Share Streak Card" width="200" /></td>
  </tr>
  <tr>
    <td align="center"><strong>Settings</strong><br/><img src="docs/screenshots/13_settings.jpg" alt="Settings" width="200" /></td>
    <td></td>
    <td></td>
    <td></td>
  </tr>
</table>

---

## Architecture & Performance Highlights

- **State Management:** `flutter_riverpod` v3 with fine-grained `.select(...)` subscriptions to minimize widget rebuilds.
- **Offline-First Caching:** Local Drift SQLite database ([`lib/core/cache/app_database.dart`](lib/core/cache/app_database.dart)) powering stale-while-revalidate (SWR) snapshots for Home, Streak, and Feed tabs ([`lib/core/cache/swr_cache_service.dart`](lib/core/cache/swr_cache_service.dart)).
- **Resilient Step Sync:** Monotonic per-day offline sync queue with exponential backoff ([`lib/core/sync/offline_step_sync_queue.dart`](lib/core/sync/offline_step_sync_queue.dart)) and periodic 90-minute Workmanager background sync ([`lib/core/sync/background_sync_scheduler.dart`](lib/core/sync/background_sync_scheduler.dart)).
- **Rendering & Media:** `RepaintBoundary` isolation on heavy animations/custom painters, lazy list builders with stable `ValueKey`s, and `cached_network_image` with device-pixel-scaled `memCacheWidth`.
- **Observability & Error Resilience:** Unified `ObservabilityService` (Sentry + Crashlytics), global `ErrorWidget.builder`, `AppErrorBoundary`, and branded `RetryErrorView`.

---

## Feature Modules (`lib/features/`)

`onboarding` · `auth` · `profile_setup` · `tabs` · `home` · `streak` · `feed` · `leaderboard` · `challenges` · `cheers` · `notifications` · `walks` · `search` · `profile` · `settings` · `share` · `share_card`

---

## Development Commands

```bash
# Install dependencies
flutter pub get

# Run locally
flutter run

# Run with Sentry enabled
flutter run --dart-define=SENTRY_DSN=https://your-key@o0.ingest.sentry.io/0 --dart-define=APP_ENV=staging

# Static analysis & tests
flutter analyze
flutter test
```
