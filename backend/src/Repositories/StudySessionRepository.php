<?php
declare(strict_types=1);

namespace StudyMate\Repositories;

final class StudySessionRepository extends Repository
{
    private const SELECT = 'SELECT ss.*, s.name AS subject_name, s.code AS subject_code
         FROM study_sessions ss
         INNER JOIN subjects s ON s.subject_id = ss.subject_id';

    protected function table(): string
    {
        return 'study_sessions';
    }

    protected function primaryKey(): string
    {
        return 'session_id';
    }

    /**
     * @param array{subject_id?:int, from?:string, to?:string} $filters
     * @return list<array<string, mixed>>
     */
    public function allForUser(int $userId, array $filters = []): array
    {
        $where = ['ss.user_id = :user_id'];
        $params = [':user_id' => $userId];

        if (isset($filters['subject_id'])) {
            $where[] = 'ss.subject_id = :subject_id';
            $params[':subject_id'] = $filters['subject_id'];
        }
        if (isset($filters['from'])) {
            $where[] = 'ss.study_date >= :from_date';
            $params[':from_date'] = $filters['from'];
        }
        if (isset($filters['to'])) {
            $where[] = 'ss.study_date <= :to_date';
            $params[':to_date'] = $filters['to'];
        }

        $stmt = $this->pdo->prepare(
            self::SELECT . ' WHERE ' . implode(' AND ', $where) . ' ORDER BY ss.study_date DESC, ss.session_id DESC'
        );
        $stmt->execute($params);

        return array_map([$this, 'map'], $stmt->fetchAll());
    }

    /** @return array<string, mixed>|null */
    public function find(int $id, int $userId): ?array
    {
        $stmt = $this->pdo->prepare(self::SELECT . ' WHERE ss.session_id = :id AND ss.user_id = :user_id LIMIT 1');
        $stmt->execute([':id' => $id, ':user_id' => $userId]);
        $row = $stmt->fetch();

        return $row ? $this->map($row) : null;
    }

    public function create(int $userId, int $subjectId, int $durationMinutes, string $studyDate): int
    {
        $stmt = $this->pdo->prepare(
            'INSERT INTO study_sessions (user_id, subject_id, duration_minutes, study_date)
             VALUES (:user_id, :subject_id, :duration_minutes, :study_date)'
        );
        $stmt->execute([
            ':user_id'          => $userId,
            ':subject_id'       => $subjectId,
            ':duration_minutes' => $durationMinutes,
            ':study_date'       => $studyDate,
        ]);

        return $this->lastInsertId();
    }

    /** @return list<array<string, mixed>> Per-subject study totals for the dashboard chart. */
    public function subjectTotals(int $userId): array
    {
        $stmt = $this->pdo->prepare(
            'SELECT
                s.subject_id,
                s.name AS subject_name,
                s.code AS subject_code,
                COALESCE(SUM(ss.duration_minutes), 0) AS total_minutes,
                COUNT(ss.session_id) AS session_count
             FROM subjects s
             LEFT JOIN study_sessions ss
                ON ss.subject_id = s.subject_id AND ss.user_id = :session_user_id
             WHERE s.user_id = :subject_user_id
             GROUP BY s.subject_id, s.name, s.code
             ORDER BY total_minutes DESC, s.name ASC'
        );
        $stmt->execute([':session_user_id' => $userId, ':subject_user_id' => $userId]);

        $totals = [];
        foreach ($stmt->fetchAll() as $row) {
            $minutes = (int) $row['total_minutes'];
            $totals[] = [
                'subject_id'    => (int) $row['subject_id'],
                'subject_name'  => $row['subject_name'],
                'subject_code'  => $row['subject_code'],
                'total_minutes' => $minutes,
                'total_hours'   => round($minutes / 60.0, 2),
                'session_count' => (int) $row['session_count'],
            ];
        }

        return $totals;
    }

    /** @param array<string, mixed> $row @return array<string, mixed> */
    private function map(array $row): array
    {
        return [
            'id'               => (int) $row['session_id'],
            'session_id'       => (int) $row['session_id'],
            'user_id'          => (int) $row['user_id'],
            'subject_id'       => (int) $row['subject_id'],
            'subject_name'     => $row['subject_name'] ?? null,
            'subject_code'     => $row['subject_code'] ?? null,
            'duration_minutes' => (int) $row['duration_minutes'],
            'study_date'       => $row['study_date'],
        ];
    }
}
