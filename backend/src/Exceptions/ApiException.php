<?php
declare(strict_types=1);

namespace StudyMate\Exceptions;

use RuntimeException;

/**
 * Thrown anywhere in the app to produce a JSON error response.
 */
final class ApiException extends RuntimeException
{
    /**
     * @param array<string, string> $errors Field-level validation messages.
     * @param array<string, string> $headers Extra response headers (e.g. Allow).
     */
    public function __construct(
        string $message,
        private readonly int $statusCode = 400,
        private readonly array $errors = [],
        private readonly array $headers = [],
    ) {
        parent::__construct($message, $statusCode);
    }

    public function statusCode(): int
    {
        return $this->statusCode;
    }

    /** @return array<string, string> */
    public function errors(): array
    {
        return $this->errors;
    }

    /** @return array<string, string> */
    public function headers(): array
    {
        return $this->headers;
    }
}
