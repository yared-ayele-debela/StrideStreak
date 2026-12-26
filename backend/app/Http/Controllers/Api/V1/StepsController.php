<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\MonthStepsRequest;
use App\Http\Requests\SyncStepsRequest;
use App\Http\Resources\DailyStepResource;
use App\Http\Resources\TodayStepsResource;
use App\Models\DailyStep;
use App\Services\StepService;
use App\Support\UserLocalDate;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class StepsController extends Controller
{
    public function sync(
        SyncStepsRequest $request,
        StepService $stepService,
    ): JsonResponse {
        $result = $stepService->syncWithValidation($request->user(), $request->entries());
        $synced = $result['steps'];

        if (! $request->isBatchPayload() && $synced->count() === 1) {
            return response()->json([
                'data' => new DailyStepResource($synced->first()),
                'validation' => $result['validation'],
            ]);
        }

        return response()->json([
            'data' => DailyStepResource::collection($synced),
            'validation' => $result['validation'],
        ]);
    }

    public function today(Request $request, StepService $stepService): TodayStepsResource
    {
        return new TodayStepsResource(
            $stepService->getTodaySummary($request->user()),
        );
    }

    public function week(Request $request, StepService $stepService): JsonResponse
    {
        return response()->json([
            'data' => $stepService->getWeekSummary($request->user()),
        ]);
    }

    public function month(MonthStepsRequest $request, StepService $stepService): JsonResponse
    {
        return response()->json([
            'data' => $stepService->getMonthSummary(
                $request->user(),
                $request->resolvedMonth(),
            ),
        ]);
    }

    public function history(Request $request): JsonResponse
    {
        $today = CarbonImmutable::parse(UserLocalDate::forUser($request->user()));
        $steps = DailyStep::query()
            ->where('user_id', $request->user()->id)
            ->whereBetween('date', [$today->subDays(30)->toDateString(), $today->toDateString()])
            ->orderByDesc('date')
            ->get();

        return response()->json([
            'data' => DailyStepResource::collection($steps),
        ]);
    }
}
