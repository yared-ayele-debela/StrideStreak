<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\ReportUserRequest;
use App\Http\Resources\ReportResource;
use App\Models\Report;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Validation\ValidationException;

class ReportController extends Controller
{
    public function store(ReportUserRequest $request, User $user): JsonResponse
    {
        if ($request->user()->id === $user->id) {
            throw ValidationException::withMessages([
                'user' => ['You cannot report yourself.'],
            ]);
        }

        $report = Report::create([
            'reporter_id' => $request->user()->id,
            'reported_user_id' => $user->id,
            'reason' => $request->validated('reason'),
            'note' => $request->validated('note'),
            'status' => Report::STATUS_PENDING,
        ]);

        return (new ReportResource($report))
            ->response()
            ->setStatusCode(201);
    }
}
