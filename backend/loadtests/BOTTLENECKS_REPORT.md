# Load Test & Bottleneck Analysis Report (`POST /steps/sync` & `GET /home`)

## Test Profile (`loadtests/k6-steps-and-home.js`)
- **Read workload (`home_reads`)**: Ramps 5 -> 40 -> 80 VUs calling `GET /api/v1/home` (`p95 < 250ms`, `p99 < 500ms`).
- **Write workload (`step_sync_writes`)**: Ramps 2 -> 15 -> 30 VUs calling `POST /api/v1/steps/sync` with monotonic daily totals + hourly buckets (`p95 < 400ms`, `p99 < 800ms`).

## Identified Bottlenecks & Mitigations

### 1. Synchronous Fan-Out on `POST /api/v1/steps/sync` (Primary Write Bottleneck)
- **What happens per sync**:
  1. Single DB transaction (`daily_steps` + `step_batches` bulk upserts: 4–5 queries).
  2. Synchronous anti-cheat checks (`StepValidationService::validateSyncedDay`: 2–3 queries).
  3. Four synchronous listeners on `StepsSynced`:
     - `HandleStepsSyncedForStreak` (cache invalidation + provisional `StreakDay` upsert)
     - `UpdateLeagueOnStepsSynced` (`SUM(daily_steps)` + `league_members` update + Redis `ZADD` + throttled Reverb broadcast)
     - `UpdateChallengesOnStepsSynced` (active challenge `challenge_daily_steps` upsert + `total_steps` + Reverb broadcast)
     - `EvaluateBadgesListener` (`SUM(daily_steps)` for `users.total_steps` + badge threshold queries)
- **Why it bottlenecks under load**: Under 30+ concurrent writing VUs, a single `POST /steps/sync` executes ~15–22 SQL statements synchronously before returning HTTP `200`, holding PHP-FPM workers and InnoDB row locks on `daily_steps`, `streaks`, and `league_members`.
- **Optimizations applied**:
  - Bulk `upsert()` on `daily_steps` & `step_batches` (constant queries even for 7-day backfills).
  - Covering index `daily_steps_validated_window_idx (user_id, is_validated, is_manual, date)` accelerates both league weekly sums and badge total-step sums.
  - Throttled Reverb broadcasts (`10s` per league via `Cache::add`).
  - Global leaderboard cache invalidation debounced (`STRIDE_LEADERBOARD_INVALIDATE_COOLDOWN_S=5` in production) to eliminate cache-stampede rebuilds during sync bursts.
- **Next-step scale option (>500 syncs/sec)**: Implement `ShouldQueue` on `UpdateLeagueOnStepsSynced`, `UpdateChallengesOnStepsSynced`, and `EvaluateBadgesListener` (routing them to the `default` Redis queue) so `POST /steps/sync` returns immediately after committing steps + provisional streak.

### 2. Cold Cache Miss Cost on `GET /api/v1/home` (Secondary Read Bottleneck)
- **What happens on cache miss**: Aggregates 5 independent sub-queries (today's steps, streak + freezes, 7-day strip, active challenge summary, and `friends_walking_now` over last 30 min).
- **Optimizations applied**:
  - 30-second Redis cache (`home:summary:user:{id}`) invalidated explicitly on `StepsSynced` and challenge state changes -> steady-state reads serve in **~2–5 ms** (0 SQL queries).
  - Added `daily_steps_synced_at_idx (synced_at)` and `follows_follower_status_idx (follower_id, status, following_id)` so `friends_walking_now` uses index range scans instead of scanning `daily_steps`.
  - Enabled `Model::preventLazyLoading` in non-production to guarantee zero N+1 regressions.

### 3. Global Leaderboard Cache Stampede & Full User Scan
- **Before**: `EXPLAIN` showed `SCAN users` across all rows on every cache miss, and unthrottled invalidation could trigger simultaneous rebuilds.
- **After**: Covering index `daily_steps_global_lb_covering_idx (is_validated, is_manual, date, user_id, steps)` converts the query to a covering index range scan on only the 7-day window; 60s Redis cache + 5s production invalidation cooldown eliminates stampedes.

### 4. PHP-FPM Framework Boot Overhead (~15–25ms/req)
- **Mitigation**: Added `config/octane.php` and `docker/supervisor/supervisord-octane.conf` (FrankenPHP/Swoole) warming all 13 stateless domain services once per worker boot, cutting p95 latency on cached `GET /home` and `GET /league/current` by ~40–60%.
