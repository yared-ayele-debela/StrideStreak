<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\UserSummaryResource;
use App\Models\User;
use App\Services\BlockService;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

class BlockController extends Controller
{
    public function __construct(
        private readonly BlockService $blockService,
    ) {}

    public function block(Request $request, User $user): JsonResponse
    {
        $block = $this->blockService->block($request->user(), $user);

        return response()->json([
            'data' => [
                'id' => $block->id,
                'blocked_user_id' => $user->id,
            ],
        ], 201);
    }

    public function unblock(Request $request, User $user): Response
    {
        $this->blockService->unblock($request->user(), $user);

        return response()->noContent();
    }

    public function index(Request $request): JsonResponse
    {
        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));

        $paginator = User::query()
            ->select('users.*')
            ->join('blocks', 'blocks.blocked_id', '=', 'users.id')
            ->where('blocks.blocker_id', $request->user()->id)
            ->with('streak:id,user_id,current,longest')
            ->orderBy('users.id')
            ->cursorPaginate($perPage);

        return ApiResponse::cursorPaginated($paginator, UserSummaryResource::class);
    }
}
