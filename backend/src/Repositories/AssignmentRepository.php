<?php
declare(strict_types=1);

namespace StudyMate\Repositories;

final class AssignmentRepository extends Repository
{
    private const SELECT = 'SELECT a.*, s.name AS subject_name, s.code AS subject_code
         FROM assignments a
         INNER JOIN subjects s ON s.subject_id = a.subject_id';

    protected function table(): string
    {
        return 'assignments';
    }

    protected function primaryKey(): string
    {
        return 'assignment_id';
    }

    /**
     * @param array{subject_id?:int, status?:string} $filters
     * @return list<array<string, mixed>>
     */
    public function allForUser(int $userId, array $filters = []): array
    {
        $where = ['a.user_id = :user_id'];
        $params = [':user_id' => $userId];

        if (isset($filters['subject_id'])) {
            $where[] = 'a.subject_id = :subject_id';
            $params[':subject_id'] = $filters['subject_id'];
        }
        if (isset($filters['status'])) {
            $where[] = 'a.status = :status';
            $params[':status'] = $filters['status'];
        }

        $sql = self::SELECT . ' WHERE ' . implode(' AND ', $where) . "
                ORDER BY
                    CASE a.status WHEN 'pending' THEN 1 ELSE 2 END,
                    a.due_date IS NULL ASC,
                    a.due_date ASC,
                    a.assignment_id DESC";

        $stmt = $this->pdo->prepare($sql);
        $stmt->execute($params);

        return array_map([$this, 'map'], $stmt->fetchAll());
    }

    /** @return array<string, mixed>|null */
    public function find(int $id, int $userId): ?array
    {
        $stmt = $this->pdo->prepare(
            self::SELECT . ' WHERE a.assignment_id = :id AND a.user_id = :user_id LIMIT 1'
        );
        $stmt->execute([':id' => $id, ':user_id' => $userId]);
        $row = $stmt->fetch();

        return $row ? $this->map($row) : null;
    }

    public function create(
        int $userId,
        int $subjectId,
        string $title,
        ?string $description,
        ?string $dueDate,
        int $estimatedHours,
        string $status,
    ): int {
        $stmt = $this->pdo->prepare(
            'INSERT INTO assignments (user_id, subject_id, title, description, due_date, estimated_hours, status)
             VALUES (:user_id, :subject_id, :title, :description, :due_date, :estimated_hours, :status)'
        );
        $stmt->execute([
            ':user_id'         => $userId,
            ':subject_id'      => $subjectId,
            ':title'           => $title,
            ':description'     => $description,
            ':due_date'        => $dueDate,
            ':estimated_hours' => $estimatedHours,
            ':status'          => $status,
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
            'id'              => (int) $row['assignment_id'],
            'assignment_id'   => (int) $row['assignment_id'],
            'user_id'         => (int) $row['user_id'],
            'subject_id'      => (int) $row['subject_id'],
            'subject_name'    => $row['subject_name'] ?? null,
            'subject_code'    => $row['subject_code'] ?? null,
            'title'           => $row['title'],
            'description'     => $row['description'],
            'due_date'        => $row['due_date'],
            'estimated_hours' => (int) $row['estimated_hours'],
            'status'          => $row['status'],
        ];
    }
}
