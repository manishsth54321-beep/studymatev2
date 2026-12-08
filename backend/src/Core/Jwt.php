<?php
declare(strict_types=1);

namespace StudyMate\Core;

use JsonException;
use StudyMate\Exceptions\ApiException;

/**
 * Stateless HMAC-SHA256 (HS256) JSON Web Tokens.
 */
final class Jwt
{
    public static function issue(int $userId, string $name, string $email): string
    {
        $now = time();

        $header = self::encode(['alg' => 'HS256', 'typ' => 'JWT']);
        $payload = self::encode([
            'sub'     => $userId,
            'user_id' => $userId,
            'name'    => $name,
            'email'   => $email,
            'iat'     => $now,
            'exp'     => $now + (int) Config::get('app.jwt.ttl'),
        ]);

        return $header . '.' . $payload . '.' . self::sign($header . '.' . $payload);
    }

    /** @return array<string, mixed>|null Decoded claims, or null when invalid/expired. */
    public static function verify(string $token): ?array
    {
        $parts = explode('.', $token);
        if (count($parts) !== 3) {
            return null;
        }

        [$header, $payload, $signature] = $parts;
        if (!hash_equals(self::sign($header . '.' . $payload), $signature)) {
            return null;
        }

        $json = self::base64UrlDecode($payload);
        if ($json === false) {
            return null;
        }

        $claims = json_decode($json, true);
        if (!is_array($claims)) {
            return null;
        }

        if (isset($claims['exp']) && (int) $claims['exp'] < time()) {
            return null;
        }

        return $claims;
    }

    private static function sign(string $data): string
    {
        $secret = (string) Config::get('app.jwt.secret', '');
        if ($secret === '') {
            error_log('[studymate] JWT_SECRET is not set. Copy .env.example to .env and set it.');
            throw new ApiException('Server is not configured correctly.', 500);
        }

        return self::base64UrlEncode(hash_hmac('sha256', $data, $secret, true));
    }

    /** @param array<string, mixed> $data */
    private static function encode(array $data): string
    {
        try {
            return self::base64UrlEncode(json_encode($data, JSON_THROW_ON_ERROR));
        } catch (JsonException) {
            throw new ApiException('Failed to create token.', 500);
        }
    }

    private static function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    private static function base64UrlDecode(string $data): string|false
    {
        $remainder = strlen($data) % 4;
        if ($remainder > 0) {
            $data .= str_repeat('=', 4 - $remainder);
        }

        return base64_decode(strtr($data, '-_', '+/'), true);
    }
}
