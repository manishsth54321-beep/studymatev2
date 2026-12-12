<?php
declare(strict_types=1);

namespace StudyMate\Repositories;

final class SubjectRepository extends Repository
{
    private const SELECT = 'SELECT
            s.*,
            (SELECT COUNT(*) FROM assignments a WHERE a.subject_id = s.subject_id AND a.user_id = s.user_id) AS assignment_count,
            (SELECT COALESCE(SUM(ss.duration_minutes), 0) FROM study_sessions ss WHERE ss.subject_id = s.subject_id AND ss.user_id = s.user_id) AS total_study_minutes
         FROM subjects s';

    protected function table(): string
    {
        return 'subjects';
    }

    protected function primaryKey(): string
    {
        return 'subject_id';
    }

    /** @return list<array<string, mixed>> */
    public function allForUser(int $userId): array
    {
        $stmt = $this->pdo->prepare(self::SELECT . ' WHERE s.user_id = :user_id ORDER BY s.name ASC, s.subject_id DESC');
        $stmt->execute([':user_id' => $userId]);

        return array_map([$this, 'map'], $stmt->fetchAll());
    }

    /** @return array<string, mixed>|null */
    public function find(int $id, int $userId): ?array
    {
        $stmt = $this->pdo->prepare(self::SELECT . ' WHERE s.subject_id = :id AND s.user_id = :user_id LIMIT 1');
        $stmt->execute([':id' => $id, ':user_id' => $userId]);
        $row = $stmt->fetch();

        return $row ? $this->map($row) : null;
    }

    public function create(int $userId, string $name, string $code, ?string $description): int
    {
        $stmt = $this->pdo->prepare(
            'INSERT INTO subjects (user_id, name, code, description) VALUES (:user_id, :name, :code, :description)'
        );
        $stmt->execute([
            ':user_id'     => $userId,
            ':name'        => $name,
            ':code'        => $code,
            ':description' => $description,
        ]);

        return $this->lastInsertId();
    }

    /** @param array<string, mixed> $columns */
    public function update(int $id, int $userId, array $columns): void
    {
        $this->updateOwned($id, $userId, $columns);
    }

    /** @param array<string, mixed> $row @return array<string, mixed> */
    private function map(array $row): array
    {
        return [
            'id'                  => (int) $row['subject_id'],
            'subject_id'          => (int) $row['subject_id'],
            'user_id'             => (int) $row['user_id'],
            'name'                => $row['name'],
            'code'                => $row['code'],
            'description'         => $row['description'],
            'assignment_count'    => (int) ($row['assignment_count'] ?? 0),
            'total_study_minutes' => (int) ($row['total_study_minutes'] ?? 0),
        ];
    }
}
