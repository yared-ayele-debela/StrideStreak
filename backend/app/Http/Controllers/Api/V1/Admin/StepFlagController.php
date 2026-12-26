<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Events\StepsSynced;
use App\Http\Controllers\Controller;
use App\Http\Resources\StepFlagResource;
use App\Models\AdminAuditLog;
use App\Models\DailyStep;
use App\Models\StepFlag;
use App\Models\User;
use App\Support\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class StepFlagController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        Gate::forUser($request->user())->authorize('viewAny', StepFlag::class);

        $query = StepFlag::query()
            ->with('user:id,name,username,leaderboard_excluded')
            ->orderByDesc('id');

        if ($request->filled('status')) {
            $query->where('status', (string) $request->query('status'));
        }
        if ($request->filled('severity')) {
            $query->where('severity', (string) $request->query('severity'));
        }
        if ($request->filled('user')) {
            $query->where('user_id', (int) $request->query('user'));
        }

        $perPage = min(100, max(1, (int) $request->query('per_page', 25)));
        $paginator = $query->cursorPaginate($perPage);

        return ApiResponse::cursorPaginated($paginator, StepFlagResource::class);
    }

    public function approve(Request $request, StepFlag $flag): StepFlagResource
    {
        Gate::forUser($request->user())->authorize('review', $flag);

        $flag->update([
            'status' => StepFlag::STATUS_APPROVED,
            'decision' => StepFlag::STATUS_APPROVED,
            'reviewed_by' => $request->user()->id,
            'reviewed_at' => now()->utc(),
        ]);

        AdminAuditLog::create([
            'admin_id' => $request->user()->id,
            'action' => 'step_flag.approved',
            'target_type' => StepFlag::class,
            'target_id' => $flag->id,
            'meta' => ['user_id' => $flag->user_id, 'date' => $flag->date->toDateString()],
            'ip_address' => $request->ip(),
        ]);

        // Release held steps if no other pending flags remain for this user & date.
        $remainingPending = StepFlag::query()
            ->where('user_id', $flag->user_id)
            ->where('date', $flag->date->toDateString())
            ->where('status', StepFlag::STATUS_PENDING)
            ->exists();

        if (! $remainingPending) {
            $step = DailyStep::query()
                ->where('user_id', $flag->user_id)
                ->where('date', $flag->date->toDateString())
                ->first();

            if ($step !== null) {
                $step->update([
                    'is_validated' => true,
                    'validation_status' => DailyStep::VALIDATION_CLEAN,
                ]);

                $flag->loadMissing('user');

                // Re-dispatch StepsSynced so streaks/leagues/challenges pick up released steps.
                event(new StepsSynced(
                    user: $flag->user,
                    date: $step->date->toDateString(),
                    steps: (int) $step->steps,
                    previousSteps: 0,
                    countsForCompetition: ! $step->is_manual,
                ));
            }
        }

        return new StepFlagResource($flag->fresh()->load('user:id,name,username,leaderboard_excluded'));
    }

    public function reject(Request $request, StepFlag $flag): StepFlagResource
    {
        Gate::forUser($request->user())->authorize('review', $flag);

        $flag->update([
            'status' => StepFlag::STATUS_REJECTED,
            'decision' => StepFlag::STATUS_REJECTED,
            'reviewed_by' => $request->user()->id,
            'reviewed_at' => now()->utc(),
        ]);

        AdminAuditLog::create([
            'admin_id' => $request->user()->id,
            'action' => 'step_flag.rejected',
            'target_type' => StepFlag::class,
            'target_id' => $flag->id,
            'meta' => ['user_id' => $flag->user_id, 'date' => $flag->date->toDateString()],
            'ip_address' => $request->ip(),
        ]);

        DailyStep::query()
            ->where('user_id', $flag->user_id)
            ->where('date', $flag->date->toDateString())
            ->update([
                'is_validated' => false,
                'validation_status' => DailyStep::VALIDATION_REJECTED,
            ]);

        return new StepFlagResource($flag->fresh()->load('user:id,name,username,leaderboard_excluded'));
    }

    public function updateExclusion(Request $request, User $user): JsonResponse
    {
        Gate::forUser($request->user())->authorize('manageExclusion', StepFlag::class);

        $validated = $request->validate([
            'excluded' => ['required', 'boolean'],
        ]);

        $excluded = (bool) $validated['excluded'];
        $user->forceFill([
            'leaderboard_excluded' => $excluded,
            'shadow_excluded' => $excluded,
        ])->save();

        if ($excluded) {
            app(\App\Services\LeagueService::class)->removeUserFromActiveRedisRanking($user);
        }

        AdminAuditLog::create([
            'admin_id' => $request->user()->id,
            'action' => 'user.exclusion_updated',
            'target_type' => User::class,
            'target_id' => $user->id,
            'meta' => ['excluded' => $excluded],
            'ip_address' => $request->ip(),
        ]);

        return response()->json([
            'data' => [
                'user_id' => $user->id,
                'leaderboard_excluded' => (bool) $user->leaderboard_excluded,
            ],
        ]);
    }
}
