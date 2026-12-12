<?php
declare(strict_types=1);

namespace StudyMate\Http\Controllers;

use StudyMate\Core\Request;
use StudyMate\Core\Response;

final class HealthController
{
    /** @param array<string, int> $params */
    public function index(Request $request, array $params = []): Response
    {
        return Response::json(['success' => true, 'status' => 'ok', 'service' => 'studymate-api', 'version' => 'v1']);
    }
}
