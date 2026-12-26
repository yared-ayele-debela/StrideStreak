<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\PostResource;
use App\Services\PostService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class FeedController extends Controller
{
    public function index(Request $request, PostService $postService): JsonResponse
    {
        $validated = $request->validate([
            'tab' => ['sometimes', 'string', 'in:following,discover'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:50'],
        ]);

        $tab = $validated['tab'] ?? 'following';
        $perPage = (int) ($validated['per_page'] ?? 20);

        $paginator = $postService->getFeed($request->user(), $tab, $perPage);

        return ApiResponse::cursorPaginated($paginator, PostResource::class);
    }
}
