<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\Response;

/**
 * Streams uploaded public media (avatars, post photos) through Laravel so that
 * CORS and Cross-Origin-Resource-Policy headers are always attached — including
 * under `php artisan serve` when accessed by Flutter Web (CanvasKit).
 */
class MediaController extends Controller
{
    public function show(Request $request, string $path): Response
    {
        $cleanPath = ltrim($path, '/');

        if ($cleanPath === '' || str_contains($cleanPath, '..')) {
            abort(404);
        }

        $disk = Storage::disk('public');
        if (! $disk->exists($cleanPath)) {
            abort(404);
        }

        $absolutePath = $disk->path($cleanPath);
        $mimeType = $disk->mimeType($cleanPath) ?: 'application/octet-stream';

        return response()->file($absolutePath, [
            'Content-Type' => $mimeType,
            'Cache-Control' => 'public, max-age=86400',
            'Access-Control-Allow-Origin' => '*',
            'Cross-Origin-Resource-Policy' => 'cross-origin',
        ]);
    }
}
