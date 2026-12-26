<p align="center">
  <img src="docs/Logo.png" alt="StrideStreak Logo" width="120" />
</p>

# StrideStreak Mobile App (Flutter)

Cross-platform Flutter client for **StrideStreak**, built with **Riverpod**, **GoRouter**, **Drift SQLite**, **Workmanager**, **flutter_map**, **Sentry**, and **Firebase Crashlytics**.

> For full platform architecture, Laravel 11 backend setup, and DevOps documentation, see the root [`README.md`](../README.md).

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
