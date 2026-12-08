<?php
declare(strict_types=1);

namespace StudyMate\Core;

use StudyMate\Exceptions\ApiException;

/**
 * Immutable-ish wrapper around the incoming HTTP request.
 */
final class Request
{
    /** Authenticated user (set by AuthMiddleware). @var array{user_id:int,name:string,email:string}|null */
    private ?array $user = null;

    /** @param array<string, mixed> $query */
    public function __construct(
        private readonly string $method,
        private readonly string $path,
        private readonly array $query,
        private readonly string $rawBody,
        private readonly string $authorization,
    ) {
    }

    public static function capture(): self
    {
        $uri = (string) parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);

        // Works under any sub-folder (XAMPP htdocs/studymate, Docker, php -S ...).
        $path = preg_match('#/api/v1(/.*)?$#', $uri, $m) === 1 ? ($m[1] ?? '/') : '';
        $path = $path === '' ? '' : (rtrim($path, '/') ?: '/');

        $authorization = $_SERVER['HTTP_AUTHORIZATION']
            ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
            ?? '';

        if ($authorization === '' && function_exists('apache_request_headers')) {
            foreach (apache_request_headers() as $name => $value) {
                if (strcasecmp((string) $name, 'Authorization') === 0) {
                    $authorization = (string) $value;
                    break;
                }
            }
        }

        return new self(
            strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET'),
            $path,
            $_GET,
            (string) file_get_contents('php://input'),
            $authorization,
        );
    }

    public function method(): string
    {
        return $this->method;
    }

    /** Path relative to /api/v1, e.g. "/subjects/3". Empty string when outside the API. */
    public function path(): string
    {
        return $this->path;
    }

    public function query(string $key): mixed
    {
        return $this->query[$key] ?? null;
    }

    public function hasQuery(string $key): bool
    {
        return isset($this->query[$key]) && $this->query[$key] !== '';
    }

    /** @return array<string, mixed> */
    public function json(): array
    {
        if (trim($this->rawBody) === '') {
            return is_array($_POST) ? $_POST : [];
        }

        $decoded = json_decode($this->rawBody, true);
        if (json_last_error() !== JSON_ERROR_NONE || !is_array($decoded)) {
            throw new ApiException('Invalid JSON request body.', 400);
        }

        return $decoded;
    }

    public function bearerToken(): ?string
    {
        if (preg_match('/^\s*Bearer\s+([A-Za-z0-9._-]+)\s*$/i', $this->authorization, $m) === 1) {
            return $m[1];
        }

        return null;
    }

    /** @param array{user_id:int,name:string,email:string} $user */
    public function setUser(array $user): void
    {
        $this->user = $user;
    }

    /** @return array{user_id:int,name:string,email:string} */
    public function user(): array
    {
        if ($this->user === null) {
            throw new ApiException('Unauthorized.', 401);
        }

        return $this->user;
    }

    public function userId(): int
    {
        return $this->user()['user_id'];
    }
}
