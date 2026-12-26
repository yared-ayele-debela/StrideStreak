import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend } from 'k6/metrics';

/**
 * StrideStreak k6 Load Test — POST /api/v1/steps/sync & GET /api/v1/home
 *
 * Prerequisites:
 *   1. Seed 200 demo users: `php artisan db:seed --class=DemoDataSeeder`
 *   2. Run against staging/local server:
 *      k6 run -e BASE_URL=http://127.0.0.1:8080 loadtests/k6-steps-and-home.js
 */

const BASE_URL = __ENV.BASE_URL || 'http://127.0.0.1:8080';
const DEMO_PASSWORD = __ENV.DEMO_PASSWORD || 'StrideDemo2026!';
const USER_POOL_SIZE = parseInt(__ENV.USER_POOL_SIZE || '50', 10);

const homeDuration = new Trend('home_duration', true);
const syncDuration = new Trend('steps_sync_duration', true);
const errorRate = new Rate('api_errors');

export const options = {
  scenarios: {
    // 75% traffic: Home screen polling & pull-to-refresh (Redis-cached 30s)
    home_reads: {
      executor: 'ramping-vus',
      exec: 'homeScenario',
      startVUs: 5,
      stages: [
        { duration: '30s', target: 40 },
        { duration: '1m', target: 80 },
        { duration: '30s', target: 0 },
      ],
    },
    // 25% traffic: Background step syncs (write + anti-cheat + downstream listeners)
    step_sync_writes: {
      executor: 'ramping-vus',
      exec: 'stepsSyncScenario',
      startVUs: 2,
      stages: [
        { duration: '30s', target: 15 },
        { duration: '1m', target: 30 },
        { duration: '30s', target: 0 },
      ],
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    api_errors: ['rate<0.01'],
    home_duration: ['p(95)<250', 'p(99)<500'],
    steps_sync_duration: ['p(95)<400', 'p(99)<800'],
  },
};

export function setup() {
  const tokens = [];
  const today = new Date().toISOString().slice(0, 10);

  for (let i = 1; i <= USER_POOL_SIZE; i++) {
    const num = String(i).padStart(3, '0');
    const res = http.post(
      `${BASE_URL}/api/v1/auth/login`,
      JSON.stringify({
        email: `demo${num}@stridestreak.app`,
        password: DEMO_PASSWORD,
        device_name: 'k6-load-test',
      }),
      { headers: { 'Content-Type': 'application/json', Accept: 'application/json' } }
    );

    if (res.status === 200) {
      const body = res.json();
      if (body && body.token) {
        tokens.push({ token: body.token, baseSteps: 4000 + i * 50 });
      }
    }
  }

  if (tokens.length === 0) {
    throw new Error(`No demo tokens acquired from ${BASE_URL}. Did you run DemoDataSeeder?`);
  }

  return { tokens, today };
}

function authHeaders(token) {
  return {
    Authorization: `Bearer ${token}`,
    'Content-Type': 'application/json',
    Accept: 'application/json',
  };
}

export function homeScenario(data) {
  const entry = data.tokens[(__VU - 1) % data.tokens.length];
  const res = http.get(`${BASE_URL}/api/v1/home`, {
    headers: authHeaders(entry.token),
    tags: { endpoint: 'GET /home' },
  });

  homeDuration.add(res.timings.duration);
  const ok = check(res, {
    'GET /home status 200': (r) => r.status === 200,
    'GET /home has today & streak': (r) => {
      const json = r.json('data');
      return json && json.today !== undefined && json.streak !== undefined;
    },
  });
  errorRate.add(!ok);
  sleep(0.5);
}

export function stepsSyncScenario(data) {
  const entry = data.tokens[(__VU - 1) % data.tokens.length];
  // Monotonically increase steps across iterations without tripping anti-cheat (>12k/hr)
  const steps = Math.min(30000, entry.baseSteps + __ITER * 120);
  const currentHour = new Date().getUTCHours();

  const payload = JSON.stringify({
    date: data.today,
    total_steps: steps,
    distance_m: Math.round(steps * 0.76),
    calories: Math.round(steps * 0.045),
    active_minutes: Math.round(steps / 105),
    source: 'health_connect',
    hourly: [
      { hour: Math.max(0, currentHour - 1), steps: 1200 },
      { hour: currentHour, steps: 900 },
    ],
  });

  const res = http.post(`${BASE_URL}/api/v1/steps/sync`, payload, {
    headers: authHeaders(entry.token),
    tags: { endpoint: 'POST /steps/sync' },
  });

  syncDuration.add(res.timings.duration);
  const ok = check(res, {
    'POST /steps/sync status 200': (r) => r.status === 200,
    'POST /steps/sync returns validation': (r) => r.json('validation.status') !== undefined,
  });
  errorRate.add(!ok);
  sleep(1.5);
}
