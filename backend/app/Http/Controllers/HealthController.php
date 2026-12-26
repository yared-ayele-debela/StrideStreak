<?php

namespace App\Http\Controllers;

use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

/**
 * Production liveness & readiness health check (`GET /health`).
 */
class HealthController extends Controller
{
    public function show(): JsonResponse
    {
        $checks = [
            'database' => $this->checkDatabase(),
            'cache' => $this->checkCache(),
        ];

        $allOk = ! in_array(false, array_column($checks, 'ok'), true);

        return response()->json([
            'status' => $allOk ? 'ok' : 'degraded',
            'timestamp' => now()->utc()->toIso8601ZuluString(),
            'version' => (string) config('app.version', '1.0.0'),
            'checks' => $checks,
        ], $allOk ? 200 : 503);
    }

    /**
     * @return array{ok: bool, latency_ms: float}
     */
    private function checkDatabase(): array
    {
        $start = microtime(true);
        try {
            DB::select('SELECT 1');

            return [
                'ok' => true,
                'latency_ms' => round((microtime(true) - $start) * 1000, 2),
            ];
        } catch (\Throwable) {
            return [
                'ok' => false,
                'latency_ms' => round((microtime(true) - $start) * 1000, 2),
            ];
        }
    }

    /**
     * @return array{ok: bool, latency_ms: float}
     */
    private function checkCache(): array
    {
        $start = microtime(true);
        try {
            $key = 'health:ping';
            Cache::put($key, 'pong', 10);
            $ok = Cache::get($key) === 'pong';

            return [
                'ok' => $ok,
                'latency_ms' => round((microtime(true) - $start) * 1000, 2),
            ];
        } catch (\Throwable) {
            return [
                'ok' => false,
                'latency_ms' => round((microtime(true) - $start) * 1000, 2),
            ];
        }
    }
}
