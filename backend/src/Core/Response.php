<?php
declare(strict_types=1);

namespace StudyMate\Core;

final class Response
{
    /**
     * @param array<string, mixed>  $data
     * @param array<string, string> $headers
     */
    private function __construct(
        private readonly array $data,
        private readonly int $status,
        private readonly array $headers = [],
    ) {
    }

    /** @param array<string, mixed> $data */
    public static function json(array $data, int $status = 200): self
    {
        return new self($data, $status);
    }

    /**
     * @param array<string, string> $errors
     * @param array<string, string> $headers
     */
    public static function error(string $message, int $status = 400, array $errors = [], array $headers = []): self
    {
        $payload = ['success' => false, 'error' => $message];
        if ($errors !== []) {
            $payload['details'] = $errors;
        }

        return new self($payload, $status, $headers);
    }

    public static function noContent(): self
    {
        return new self([], 204);
    }

    public function send(): void
    {
        http_response_code($this->status);

        header('Content-Type: application/json; charset=utf-8');
        header('Access-Control-Allow-Origin: ' . (string) Config::get('app.cors.allowed_origin', '*'));
        header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
        header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');
        foreach ($this->headers as $name => $value) {
            header($name . ': ' . $value);
        }

        if ($this->status !== 204) {
            echo json_encode($this->data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        }
    }
}
