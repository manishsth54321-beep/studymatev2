<?php
declare(strict_types=1);

namespace StudyMate\Core;

/**
 * Reads files from /config using dot notation, e.g. Config::get('app.jwt.ttl').
 */
final class Config
{
    /** @var array<string, array<string, mixed>> */
    private static array $files = [];

    private static string $directory = '';

    public static function setDirectory(string $directory): void
    {
        self::$directory = rtrim($directory, '/');
        self::$files = [];
    }

    public static function get(string $key, mixed $default = null): mixed
    {
        $segments = explode('.', $key);
        $file = array_shift($segments);

        if (!isset(self::$files[$file])) {
            $path = self::$directory . '/' . $file . '.php';
            self::$files[$file] = is_file($path) ? (require $path) : [];
        }

        $value = self::$files[$file];
        foreach ($segments as $segment) {
            if (!is_array($value) || !array_key_exists($segment, $value)) {
                return $default;
            }
            $value = $value[$segment];
        }

        return $value;
    }
}
