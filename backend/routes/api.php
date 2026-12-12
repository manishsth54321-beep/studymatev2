<?php
declare(strict_types=1);

use StudyMate\Core\Router;
use StudyMate\Http\Controllers\AssignmentController;
use StudyMate\Http\Controllers\AuthController;
use StudyMate\Http\Controllers\HealthController;
use StudyMate\Http\Controllers\StudySessionController;
use StudyMate\Http\Controllers\SubjectController;

/** @var Router $router  All paths are relative to /api/v1 */

// Public
$router->get('/health', [HealthController::class, 'index'], auth: false);
$router->post('/auth/register', [AuthController::class, 'register'], auth: false);
$router->post('/auth/login', [AuthController::class, 'login'], auth: false);

// Subjects
$router->get('/subjects', [SubjectController::class, 'index']);
$router->post('/subjects', [SubjectController::class, 'store']);
$router->get('/subjects/{id}', [SubjectController::class, 'show']);
$router->put('/subjects/{id}', [SubjectController::class, 'update']);   // also PATCH
$router->delete('/subjects/{id}', [SubjectController::class, 'destroy']);

// Assignments
$router->get('/assignments', [AssignmentController::class, 'index']);
$router->post('/assignments', [AssignmentController::class, 'store']);
$router->get('/assignments/{id}', [AssignmentController::class, 'show']);
$router->put('/assignments/{id}', [AssignmentController::class, 'update']); // also PATCH
$router->delete('/assignments/{id}', [AssignmentController::class, 'destroy']);

// Study sessions
$router->get('/study-sessions', [StudySessionController::class, 'index']);
$router->post('/study-sessions', [StudySessionController::class, 'store']);
$router->get('/study-sessions/{id}', [StudySessionController::class, 'show']);
$router->delete('/study-sessions/{id}', [StudySessionController::class, 'destroy']);
