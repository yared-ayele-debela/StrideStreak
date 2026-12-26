<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\HomeSummaryResource;
use App\Services\HomeSummaryService;
use Illuminate\Http\Request;

class HomeController extends Controller
{
    public function show(
        Request $request,
        HomeSummaryService $homeSummaryService,
    ): HomeSummaryResource {
        return new HomeSummaryResource(
            $homeSummaryService->getSummary($request->user()),
        );
    }
}
