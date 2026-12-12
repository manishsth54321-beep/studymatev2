<?php
declare(strict_types=1);

namespace StudyMate\Core;

use StudyMate\Exceptions\ApiException;
use StudyMate\Http\Middleware\AuthMiddleware;

/**
 * Tiny router: maps "METHOD /path/{param}" to [Controller::class, 'method'].
 */
final class Router
{
    /** @var list<array{method:string, regex:string, handler:array{0:class-string,1:string}, auth:bool}> */
    private array $routes = [];

    /** @param array{0:class-string,1:string} $handler */
    public function add(string $method, string $path, array $handler, bool $auth = true): void
    {
        $regex = preg_replace('#\{(\w+)\}#', '(?P<$1>[0-9]+)', $path);
        $this->routes[] = [
            'method'  => strtoupper($method),
            'regex'   => '#^' . $regex . '$#',
            'handler' => $handler,
            'auth'    => $auth,
        ];
    }

    /** @param array{0:class-string,1:string} $handler */
    public function get(string $path, array $handler, bool $auth = true): void
    {
        $this->add('GET', $path, $handler, $auth);
    }

    /** @param array{0:class-string,1:string} $handler */
    public function post(string $path, array $handler, bool $auth = true): void
    {
        $this->add('POST', $path, $handler, $auth);
    }

    /** @param array{0:class-string,1:string} $handler */
    public function put(string $path, array $handler, bool $auth = true): void
    {
        $this->add('PUT', $path, $handler, $auth);
        $this->add('PATCH', $path, $handler, $auth);
    }

    /** @param array{0:class-string,1:string} $handler */
    public function delete(string $path, array $handler, bool $auth = true): void
    {
        $this->add('DELETE', $path, $handler, $auth);
    }

    public function dispatch(Request $request): Response
    {
        if ($request->method() === 'OPTIONS') {
            return Response::noContent();
        }

        $allowed = [];
        foreach ($this->routes as $route) {
            if (preg_match($route['regex'], $request->path(), $matches) !== 1) {
                continue;
            }

            if ($route['method'] !== $request->method()) {
                $allowed[] = $route['method'];
                continue;
            }

            if ($route['auth']) {
                (new AuthMiddleware())->handle($request);
            }

            $params = array_map('intval', array_filter(
                $matches,
                static fn ($key) => is_string($key),
                ARRAY_FILTER_USE_KEY,
            ));

            [$class, $action] = $route['handler'];

            return (new $class())->$action($request, $params);
        }

        if ($allowed !== []) {
            throw new ApiException(
                'Method not allowed.',
                405,
                [],
                ['Allow' => implode(', ', array_unique($allowed))],
            );
        }

        throw new ApiException('Endpoint not found.', 404);
    }
}
