<?php
declare(strict_types=1);

namespace StudyMate\Core;

use PDO;
use PDOException;
use StudyMate\Exceptions\ApiException;

final class Database
{
    private static ?PDO $connection = null;

    public static function connection(): PDO
    {
        if (self::$connection instanceof PDO) {
            return self::$connection;
        }

        $dsn = sprintf(
            'mysql:host=%s;port=%s;dbname=%s;charset=%s',
            Config::get('database.host'),
            Config::get('database.port'),
            Config::get('database.name'),
            Config::get('database.charset'),
        );

        try {
            self::$connection = new PDO(
                $dsn,
                (string) Config::get('database.user'),
                (string) Config::get('database.password'),
                [
                    PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
                    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                    PDO::ATTR_EMULATE_PREPARES   => false,
                ],
            );
        } catch (PDOException $e) {
            error_log('[studymate] DB connection failed: ' . $e->getMessage());
            throw new ApiException(
                'Database connection failed. Ensure MySQL is running and studymate_db is imported.',
                500,
            );
        }

        return self::$connection;
    }
}
