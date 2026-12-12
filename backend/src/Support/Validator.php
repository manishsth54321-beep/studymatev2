<?php
declare(strict_types=1);

namespace StudyMate\Support;

use DateTimeImmutable;
use Exception;

/**
 * Stateless input parsing helpers shared by controllers.
 */
final class Validator
{
    /** Strictly positive integer from int or numeric string, else null. */
    public static function positiveInt(mixed $value): ?int
    {
        if (is_int($value)) {
            return $value > 0 ? $value : null;
        }

        if (is_string($value) && preg_match('/^[1-9]\d*$/', trim($value)) === 1) {
            return (int) trim($value);
        }

        return null;
    }

    /** Integer 1..500 (rounds numeric input), else null. */
    public static function estimatedHours(mixed $value): ?int
    {
        if (is_int($value)) {
            return ($value >= 1 && $value <= 500) ? $value : null;
        }

        if (is_numeric($value)) {
            $hours = (int) round((float) $value);
            return ($hours >= 1 && $hours <= 500) ? $hours : null;
        }

        return null;
    }

    /** Parse any date/time string to "Y-m-d H:i:s", else null. */
    public static function dateTime(string $value): ?string
    {
        return self::format($value, 'Y-m-d H:i:s');
    }

    /** Parse any date string to "Y-m-d", else null. */
    public static function date(string $value): ?string
    {
        return self::format($value, 'Y-m-d');
    }

    /** Trimmed string, or null when empty. */
    public static function optionalText(mixed $value): ?string
    {
        if ($value === null) {
            return null;
        }

        $text = trim((string) $value);
        return $text === '' ? null : $text;
    }

    private static function format(string $value, string $format): ?string
    {
        $trimmed = trim($value);
        if ($trimmed === '') {
            return null;
        }

        try {
            return (new DateTimeImmutable($trimmed))->format($format);
        } catch (Exception) {
            return null;
        }
    }
}
