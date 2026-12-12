<?php
declare(strict_types=1);

/**
 * Front controller: every /api/v1/* request enters here.
 */

use StudyMate\Core\Config;
use StudyMate\Core\Env;
use StudyMate\Core\Request;
use StudyMate\Core\Response;
use StudyMate\Core\Router;
use StudyMate\Exceptions\ApiException;

$root = dirname(__DIR__);

require $root . '/bootstrap/autoload.php';

Env::load($root . '/.env');
Config::setDirectory($root . '/config');

try {
    $router = new Router();
    require $root . '/routes/api.php';

    $response = $router->dispatch(Request::capture());
} catch (ApiException $e) {
    $response = Response::error($e->getMessage(), $e->statusCode(), $e->errors(), $e->headers());
} catch (PDOException $e) {
    error_log('[studymate] ' . $e->getMessage());
    $response = Response::error('Database operation failed.', 500);
} catch (Throwable $e) {
    error_log('[studymate] ' . $e);
    $response = Response::error(
        (bool) Config::get('app.debug') ? $e->getMessage() : 'Internal server error.',
        500,
    );
}

$response->send();
