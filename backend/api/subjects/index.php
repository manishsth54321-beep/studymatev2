<?php
declare(strict_types=1);

require_once __DIR__ . '/../config/db.php';

$method = requireMethod(['GET', 'POST', 'PUT', 'PATCH', 'DELETE']);
$pdo = getDbConnection();
$user = requireAuth($pdo);
$userId = $user['user_id'];

function formatSubjectRow(array $row): array
{
    return [
        'subject_id' => (int) $row['subject_id'],
        'user_id' => (int) $row['user_id'],
        'name' => $row['name'],
        'code' => $row['code'],
        'description' => $row['description'],
        'assignment_count' => (int) ($row['assignment_count'] ?? 0),
        'total_study_minutes' => (int) ($row['total_study_minutes'] ?? 0),
    ];
}

function fetchSubjectById(PDO $pdo, int $subjectId, int $userId): ?array
{
    $stmt = $pdo->prepare(
        'SELECT
            s.*,
            (SELECT COUNT(*) FROM assignments a WHERE a.subject_id = s.subject_id AND a.user_id = s.user_id) AS assignment_count,
            (SELECT COALESCE(SUM(ss.duration_minutes), 0) FROM study_sessions ss WHERE ss.subject_id = s.subject_id AND ss.user_id = s.user_id) AS total_study_minutes
         FROM subjects s
         WHERE s.subject_id = :subject_id AND s.user_id = :user_id
         LIMIT 1'
    );
    $stmt->execute([
        ':subject_id' => $subjectId,
        ':user_id' => $userId,
    ]);
    $row = $stmt->fetch();

    return $row ? formatSubjectRow($row) : null;
}

try {
    if ($method === 'GET') {
        if (isset($_GET['id']) || isset($_GET['subject_id'])) {
            $id = parsePositiveInt($_GET['id'] ?? $_GET['subject_id']);
            if ($id === null) {
                sendError('Invalid subject_id.', 400);
            }

            $subject = fetchSubjectById($pdo, $id, $userId);
            if ($subject === null) {
                sendError('Subject not found.', 404);
            }

            sendJson([
                'success' => true,
                'data' => $subject,
            ]);
        }

        $stmt = $pdo->prepare(
            'SELECT
                s.*,
                (SELECT COUNT(*) FROM assignments a WHERE a.subject_id = s.subject_id AND a.user_id = s.user_id) AS assignment_count,
                (SELECT COALESCE(SUM(ss.duration_minutes), 0) FROM study_sessions ss WHERE ss.subject_id = s.subject_id AND ss.user_id = s.user_id) AS total_study_minutes
             FROM subjects s
             WHERE s.user_id = :user_id
             ORDER BY s.name ASC, s.subject_id DESC'
        );
        $stmt->execute([':user_id' => $userId]);
        $subjects = array_map('formatSubjectRow', $stmt->fetchAll());

        sendJson([
            'success' => true,
            'data' => $subjects,
        ]);
    }

    $input = getJsonInput();

    if ($method === 'POST') {
        $name = trim((string) ($input['name'] ?? ''));
        $code = trim((string) ($input['code'] ?? ''));
        $description = isset($input['description']) && trim((string) $input['description']) !== ''
            ? trim((string) $input['description'])
            : null;

        $errors = [];
        if ($name === '' || mb_strlen($name) > 100) {
            $errors['name'] = 'Subject name is required and must be at most 100 characters.';
        }
        if ($code === '' || mb_strlen($code) > 20) {
            $errors['code'] = 'Subject code is required and must be at most 20 characters.';
        }

        if (!empty($errors)) {
            sendError('Validation failed.', 422, $errors);
        }

        $stmt = $pdo->prepare(
            'INSERT INTO subjects (user_id, name, code, description)
             VALUES (:user_id, :name, :code, :description)'
        );
        $stmt->execute([
            ':user_id' => $userId,
            ':name' => $name,
            ':code' => strtoupper($code),
            ':description' => $description,
        ]);

        $created = fetchSubjectById($pdo, (int) $pdo->lastInsertId(), $userId);
        sendJson([
            'success' => true,
            'message' => 'Subject created.',
            'data' => $created,
        ], 201);
    }

    if ($method === 'PUT' || $method === 'PATCH') {
        $id = resolveRequestId($input, 'subject_id');
        if ($id === null) {
            sendError('A valid subject_id is required.', 400);
        }

        if (!verifyOwnedRecord($pdo, 'subjects', $id, $userId)) {
            sendError('Subject not found.', 404);
        }

        $fields = [];
        $params = [
            ':subject_id' => $id,
            ':user_id' => $userId,
        ];
        $errors = [];

        if (array_key_exists('name', $input)) {
            $name = trim((string) $input['name']);
            if ($name === '' || mb_strlen($name) > 100) {
                $errors['name'] = 'Subject name must be non-empty and at most 100 characters.';
            } else {
                $fields[] = 'name = :name';
                $params[':name'] = $name;
            }
        }

        if (array_key_exists('code', $input)) {
            $code = trim((string) $input['code']);
            if ($code === '' || mb_strlen($code) > 20) {
                $errors['code'] = 'Subject code must be non-empty and at most 20 characters.';
            } else {
                $fields[] = 'code = :code';
                $params[':code'] = strtoupper($code);
            }
        }

        if (array_key_exists('description', $input)) {
            $description = $input['description'] !== null ? trim((string) $input['description']) : '';
            $fields[] = 'description = :description';
            $params[':description'] = $description !== '' ? $description : null;
        }

        if (!empty($errors)) {
            sendError('Validation failed.', 422, $errors);
        }

        if (empty($fields)) {
            sendError('No valid fields provided for update.', 400);
        }

        $sql = 'UPDATE subjects SET ' . implode(', ', $fields) . ' WHERE subject_id = :subject_id AND user_id = :user_id';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $updated = fetchSubjectById($pdo, $id, $userId);
        sendJson([
            'success' => true,
            'message' => 'Subject updated.',
            'data' => $updated,
        ]);
    }

    if ($method === 'DELETE') {
        $id = resolveRequestId($input, 'subject_id');
        if ($id === null) {
            sendError('A valid subject_id is required.', 400);
        }

        $stmt = $pdo->prepare('DELETE FROM subjects WHERE subject_id = :subject_id AND user_id = :user_id');
        $stmt->execute([
            ':subject_id' => $id,
            ':user_id' => $userId,
        ]);

        if ($stmt->rowCount() === 0) {
            sendError('Subject not found.', 404);
        }

        sendJson([
            'success' => true,
            'message' => 'Subject deleted.',
        ]);
    }
} catch (PDOException $e) {
    sendError('Database operation failed.', 500);
}
