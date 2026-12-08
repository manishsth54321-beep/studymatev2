<?php
declare(strict_types=1);

require_once __DIR__ . '/../config/db.php';

$method = requireMethod(['GET', 'POST', 'DELETE']);
$pdo = getDbConnection();
$user = requireAuth($pdo);
$userId = $user['user_id'];

function formatStudySessionRow(array $row): array
{
    return [
        'session_id' => (int) $row['session_id'],
        'user_id' => (int) $row['user_id'],
        'subject_id' => (int) $row['subject_id'],
        'subject_name' => $row['subject_name'] ?? null,
        'subject_code' => $row['subject_code'] ?? null,
        'duration_minutes' => (int) $row['duration_minutes'],
        'study_date' => $row['study_date'],
    ];
}

function fetchStudySessionById(PDO $pdo, int $sessionId, int $userId): ?array
{
    $stmt = $pdo->prepare(
        'SELECT
            ss.*,
            s.name AS subject_name,
            s.code AS subject_code
         FROM study_sessions ss
         INNER JOIN subjects s ON s.subject_id = ss.subject_id
         WHERE ss.session_id = :session_id AND ss.user_id = :user_id
         LIMIT 1'
    );
    $stmt->execute([
        ':session_id' => $sessionId,
        ':user_id' => $userId,
    ]);
    $row = $stmt->fetch();

    return $row ? formatStudySessionRow($row) : null;
}

function fetchSubjectTotals(PDO $pdo, int $userId): array
{
    $stmt = $pdo->prepare(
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
    $stmt->execute([
        ':session_user_id' => $userId,
        ':subject_user_id' => $userId,
    ]);

    $totals = [];
    foreach ($stmt->fetchAll() as $row) {
        $minutes = (int) $row['total_minutes'];
        $totals[] = [
            'subject_id' => (int) $row['subject_id'],
            'subject_name' => $row['subject_name'],
            'subject_code' => $row['subject_code'],
            'total_minutes' => $minutes,
            'total_hours' => round($minutes / 60.0, 2),
            'session_count' => (int) $row['session_count'],
        ];
    }

    return $totals;
}

try {
    if ($method === 'GET') {
        if (isset($_GET['id']) || isset($_GET['session_id'])) {
            $id = parsePositiveInt($_GET['id'] ?? $_GET['session_id']);
            if ($id === null) {
                sendError('Invalid session_id.', 400);
            }

            $session = fetchStudySessionById($pdo, $id, $userId);
            if ($session === null) {
                sendError('Study session not found.', 404);
            }

            sendJson([
                'success' => true,
                'data' => $session,
            ]);
        }

        $where = ['ss.user_id = :user_id'];
        $params = [':user_id' => $userId];

        if (isset($_GET['subject_id']) && $_GET['subject_id'] !== '') {
            $subjectId = parsePositiveInt($_GET['subject_id']);
            if ($subjectId === null) {
                sendError('Invalid subject_id filter.', 422);
            }
            $where[] = 'ss.subject_id = :subject_id';
            $params[':subject_id'] = $subjectId;
        }

        if (isset($_GET['from']) && trim((string) $_GET['from']) !== '') {
            $from = normalizeDate((string) $_GET['from']);
            if ($from === null) {
                sendError('Invalid from date filter.', 422);
            }
            $where[] = 'ss.study_date >= :from_date';
            $params[':from_date'] = $from;
        }

        if (isset($_GET['to']) && trim((string) $_GET['to']) !== '') {
            $to = normalizeDate((string) $_GET['to']);
            if ($to === null) {
                sendError('Invalid to date filter.', 422);
            }
            $where[] = 'ss.study_date <= :to_date';
            $params[':to_date'] = $to;
        }

        $sql = 'SELECT
                    ss.*,
                    s.name AS subject_name,
                    s.code AS subject_code
                FROM study_sessions ss
                INNER JOIN subjects s ON s.subject_id = ss.subject_id
                WHERE ' . implode(' AND ', $where) . '
                ORDER BY ss.study_date DESC, ss.session_id DESC';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $sessions = array_map('formatStudySessionRow', $stmt->fetchAll());

        $totalMinutes = 0;
        foreach ($sessions as $session) {
            $totalMinutes += $session['duration_minutes'];
        }

        $subjectTotals = fetchSubjectTotals($pdo, $userId);

        sendJson([
            'success' => true,
            'summary' => [
                'session_count' => count($sessions),
                'total_minutes' => $totalMinutes,
                'total_hours' => round($totalMinutes / 60.0, 2),
            ],
            'subject_totals' => $subjectTotals,
            'data' => $sessions,
        ]);
    }

    $input = getJsonInput();

    if ($method === 'POST') {
        $subjectId = parsePositiveInt($input['subject_id'] ?? null);
        $durationMinutes = parsePositiveInt($input['duration_minutes'] ?? null);
        $studyDate = date('Y-m-d');

        $errors = [];

        if ($subjectId === null) {
            $errors['subject_id'] = 'A valid subject_id is required.';
        } elseif (!verifyOwnedRecord($pdo, 'subjects', $subjectId, $userId)) {
            $errors['subject_id'] = 'Subject not found or does not belong to the user.';
        }

        if ($durationMinutes === null || $durationMinutes > 1440) {
            $errors['duration_minutes'] = 'duration_minutes must be an integer between 1 and 1440.';
        }

        if (array_key_exists('study_date', $input) && $input['study_date'] !== null && trim((string) $input['study_date']) !== '') {
            $parsedDate = normalizeDate((string) $input['study_date']);
            if ($parsedDate === null) {
                $errors['study_date'] = 'study_date must be a valid YYYY-MM-DD date.';
            } else {
                $studyDate = $parsedDate;
            }
        }

        if (!empty($errors)) {
            sendError('Validation failed.', 422, $errors);
        }

        $stmt = $pdo->prepare(
            'INSERT INTO study_sessions (user_id, subject_id, duration_minutes, study_date)
             VALUES (:user_id, :subject_id, :duration_minutes, :study_date)'
        );
        $stmt->execute([
            ':user_id' => $userId,
            ':subject_id' => $subjectId,
            ':duration_minutes' => $durationMinutes,
            ':study_date' => $studyDate,
        ]);

        $created = fetchStudySessionById($pdo, (int) $pdo->lastInsertId(), $userId);
        sendJson([
            'success' => true,
            'message' => 'Study session logged.',
            'data' => $created,
            'subject_totals' => fetchSubjectTotals($pdo, $userId),
        ], 201);
    }

    if ($method === 'DELETE') {
        $id = resolveRequestId($input, 'session_id');
        if ($id === null) {
            sendError('A valid session_id is required.', 400);
        }

        $stmt = $pdo->prepare('DELETE FROM study_sessions WHERE session_id = :session_id AND user_id = :user_id');
        $stmt->execute([
            ':session_id' => $id,
            ':user_id' => $userId,
        ]);

        if ($stmt->rowCount() === 0) {
            sendError('Study session not found.', 404);
        }

        sendJson([
            'success' => true,
            'message' => 'Study session deleted.',
        ]);
    }
} catch (PDOException $e) {
    sendError('Database operation failed.', 500);
}
