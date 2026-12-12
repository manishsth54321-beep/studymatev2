<?php
declare(strict_types=1);

namespace StudyMate\Repositories;

use PDO;
use StudyMate\Core\Database;

/**
 * Base class for all data access. Controllers never write SQL.
 */
abstract class Repository
{
    protected PDO $pdo;

    public function __construct(?PDO $pdo = null)
    {
        $this->pdo = $pdo ?? Database::connection();
    }

    /** Table name. */
    abstract protected function table(): string;

    /** Primary key column. */
    abstract protected function primaryKey(): string;

    public function ownedBy(int $id, int $userId): bool
    {
        $stmt = $this->pdo->prepare(sprintf(
            'SELECT 1 FROM %s WHERE %s = :id AND user_id = :user_id LIMIT 1',
            $this->table(),
            $this->primaryKey(),
        ));
        $stmt->execute([':id' => $id, ':user_id' => $userId]);

        return (bool) $stmt->fetchColumn();
    }

    /** @return bool true when a row was deleted. */
    public function deleteOwned(int $id, int $userId): bool
    {
        $stmt = $this->pdo->prepare(sprintf(
            'DELETE FROM %s WHERE %s = :id AND user_id = :user_id',
            $this->table(),
            $this->primaryKey(),
        ));
        $stmt->execute([':id' => $id, ':user_id' => $userId]);

        return $stmt->rowCount() > 0;
    }

    /**
     * Update the given columns on a row owned by the user.
     * Column names come from controller code only, never from request input.
     *
     * @param array<string, mixed> $columns column => value
     */
    protected function updateOwned(int $id, int $userId, array $columns): void
    {
        $assignments = array_map(static fn (string $c): string => "$c = :$c", array_keys($columns));

        $stmt = $this->pdo->prepare(sprintf(
            'UPDATE %s SET %s WHERE %s = :__id AND user_id = :__user_id',
            $this->table(),
            implode(', ', $assignments),
            $this->primaryKey(),
        ));

        foreach ($columns as $column => $value) {
            $stmt->bindValue(':' . $column, $value);
        }
        $stmt->bindValue(':__id', $id, PDO::PARAM_INT);
        $stmt->bindValue(':__user_id', $userId, PDO::PARAM_INT);
        $stmt->execute();
    }

    protected function lastInsertId(): int
    {
        return (int) $this->pdo->lastInsertId();
    }
}
