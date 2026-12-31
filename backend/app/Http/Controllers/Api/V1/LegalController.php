<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;

class LegalController extends Controller
{
    /**
     * GET /api/v1/legal/versions
     */
    public function versions(): JsonResponse
    {
        return response()->json([
            'data' => [
                'terms_version' => (string) config('stride.legal.terms_version', '1.0.0'),
                'privacy_version' => (string) config('stride.legal.privacy_version', '1.0.0'),
                'min_supported_version' => (string) config('stride.legal.min_supported_version', '1.0.0'),
                'effective_date' => (string) config('stride.legal.effective_date', '2026-01-01'),
                'terms_url' => (string) config('stride.legal.terms_url', 'https://stridestreak.app/legal/terms'),
                'privacy_url' => (string) config('stride.legal.privacy_url', 'https://stridestreak.app/legal/privacy'),
            ],
        ]);
    }
}
