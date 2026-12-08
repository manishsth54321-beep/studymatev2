<?php
declare(strict_types=1);

require_once __DIR__ . '/../config/db.php';

$method = requireMethod(['GET', 'POST', 'PUT', 'PATCH', 'DELETE']);
$pdo = getDbConnection();
$user = requireAuth($pdo);
$userId = $user['user_id'];

const ALLOWED_ASSIGNMENT_STATUSES = ['pending', 'completed'];

function formatAssignmentRow(array $row): array
{
    return [
        'assignment_id' => (int) $row['assignment_id'],
        'user_id' => (int) $row['user_id'],
        'subject_id' => (int) $row['subject_id'],
        'subject_name' => $row['subject_name'] ?? null,
        'subject_code' => $row['subject_code'] ?? null,
        'title' => $row['title'],
        'description' => $row['description'],
        'due_date' => $row['due_date'],
        'estimated_hours' => (int) $row['estimated_hours'],
        'status' => $row['status'],
    ];
}

function fetchAssignmentById(PDO $pdo, int $assignmentId, int $userId): ?array
{
    $stmt = $pdo->prepare(
        'SELECT a.*, s.name AS subject_name, s.code AS subject_code
         FROM assignments a
         INNER JOIN subjects s ON s.subject_id = a.subject_id
         WHERE a.assignment_id = :assignment_id AND a.user_id = :user_id
         LIMIT 1'
    );
    $stmt->execute([
        ':assignment_id' => $assignmentId,
        ':user_id' => $userId,
    ]);
    $row = $stmt->fetch();

    return $row ? formatAssignmentRow($row) : null;
}

function parseEstimatedHours(mixed $value): ?int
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

try {
    if ($method === 'GET') {
        if (isset($_GET['id']) || isset($_GET['assignment_id'])) {
            $id = parsePositiveInt($_GET['id'] ?? $_GET['assignment_id']);
            if ($id === null) {
                sendError('Invalid assignment_id.', 400);
            }

            $assignment = fetchAssignmentById($pdo, $id, $userId);
            if ($assignment === null) {
                sendError('Assignment not found.', 404);
            }

            sendJson([
                'success' => true,
                'data' => $assignment,
            ]);
        }

        $where = ['a.user_id = :user_id'];
        $params = [':user_id' => $userId];

        if (isset($_GET['subject_id']) && $_GET['subject_id'] !== '') {
            $subjectId = parsePositiveInt($_GET['subject_id']);
            if ($subjectId === null) {
                sendError('Invalid subject_id filter.', 422);
            }
            $where[] = 'a.subject_id = :subject_id';
            $params[':subject_id'] = $subjectId;
        }

        if (isset($_GET['status']) && $_GET['status'] !== '') {
            $status = trim((string) $_GET['status']);
            if (!in_array($status, ALLOWED_ASSIGNMENT_STATUSES, true)) {
                sendError('Invalid status filter. Allowed: pending, completed.', 422);
            }
            $where[] = 'a.status = :status';
            $params[':status'] = $status;
        }

        $sql = 'SELECT a.*, s.name AS subject_name, s.code AS subject_code
                FROM assignments a
                INNER JOIN subjects s ON s.subject_id = a.subject_id
                WHERE ' . implode(' AND ', $where) . '
                ORDER BY
                    CASE a.status WHEN \'pending\' THEN 1 ELSE 2 END,
                    a.due_date IS NULL ASC,
                    a.due_date ASC,
                    a.assignment_id DESC';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $assignments = array_map('formatAssignmentRow', $stmt->fetchAll());

        sendJson([
            'success' => true,
            'data' => $assignments,
        ]);
    }

    $input = getJsonInput();

    if ($method === 'POST') {
        $subjectId = parsePositiveInt($input['subject_id'] ?? null);
        $title = trim((string) ($input['title'] ?? ''));
        $description = isset($input['description']) && trim((string) $input['description']) !== ''
            ? trim((string) $input['description'])
            : null;
        $status = isset($input['status']) && trim((string) $input['status']) !== ''
            ? trim((string) $input['status'])
            : 'pending';

        $estimatedHours = 2;
        $errors = [];

        if ($subjectId === null) {
            $errors['subject_id'] = 'A valid subject_id is required.';
        } elseif (!verifyOwnedRecord($pdo, 'subjects', $subjectId, $userId)) {
            $errors['subject_id'] = 'Subject not found or does not belong to the user.';
        }

        if ($title === '' || mb_strlen($title) > 150) {
            $errors['title'] = 'Title is required and must be at most 150 characters.';
        }

        if (array_key_exists('estimated_hours', $input) && $input['estimated_hours'] !== null && $input['estimated_hours'] !== '') {
            $parsedHours = parseEstimatedHours($input['estimated_hours']);
            if ($parsedHours === null) {
                $errors['estimated_hours'] = 'estimated_hours must be an integer between 1 and 500.';
            } else {
                $estimatedHours = $parsedHours;
            }
        }

        if (!in_array($status, ALLOWED_ASSIGNMENT_STATUSES, true)) {
            $errors['status'] = 'Status must be one of: pending, completed.';
        }

        $dueDate = null;
        if (array_key_exists('due_date', $input) && $input['due_date'] !== null && trim((string) $input['due_date']) !== '') {
            $dueDate = normalizeDateTime((string) $input['due_date']);
            if ($dueDate === null) {
                $errors['due_date'] = 'due_date must be a valid date or datetime string.';
            }
        }

        if (!empty($errors)) {
            sendError('Validation failed.', 422, $errors);
        }

        $stmt = $pdo->prepare(
            'INSERT INTO assignments (user_id, subject_id, title, description, due_date, estimated_hours, status)
             VALUES (:user_id, :subject_id, :title, :description, :due_date, :estimated_hours, :status)'
        );
        $stmt->execute([
            ':user_id' => $userId,
            ':subject_id' => $subjectId,
            ':title' => $title,
            ':description' => $description,
            ':due_date' => $dueDate,
            ':estimated_hours' => $estimatedHours,
            ':status' => $status,
        ]);

        $created = fetchAssignmentById($pdo, (int) $pdo->lastInsertId(), $userId);
        sendJson([
            'success' => true,
            'message' => 'Assignment created.',
            'data' => $created,
        ], 201);
    }

    if ($method === 'PUT' || $method === 'PATCH') {
        $id = resolveRequestId($input, 'assignment_id');
        if ($id === null) {
            sendError('A valid assignment_id is required.', 400);
        }

        if (!verifyOwnedRecord($pdo, 'assignments', $id, $userId)) {
            sendError('Assignment not found.', 404);
        }

        $fields = [];
        $params = [
            ':assignment_id' => $id,
            ':user_id' => $userId,
        ];
        $errors = [];

        if (array_key_exists('subject_id', $input)) {
            $subjectId = parsePositiveInt($input['subject_id']);
            if ($subjectId === null || !verifyOwnedRecord($pdo, 'subjects', $subjectId, $userId)) {
                $errors['subject_id'] = 'Subject not found or does not belong to the user.';
            } else {
                $fields[] = 'subject_id = :subject_id';
                $params[':subject_id'] = $subjectId;
            }
        }

        if (array_key_exists('title', $input)) {
            $title = trim((string) $input['title']);
            if ($title === '' || mb_strlen($title) > 150) {
                $errors['title'] = 'Title must be non-empty and at most 150 characters.';
            } else {
                $fields[] = 'title = :title';
                $params[':title'] = $title;
            }
        }

        if (array_key_exists('description', $input)) {
            $description = $input['description'] !== null ? trim((string) $input['description']) : '';
            $fields[] = 'description = :description';
            $params[':description'] = $description !== '' ? $description : null;
        }

        if (array_key_exists('due_date', $input)) {
            if ($input['due_date'] === null || trim((string) $input['due_date']) === '') {
                $fields[] = 'due_date = :due_date';
                $params[':due_date'] = null;
            } else {
                $dueDate = normalizeDateTime((string) $input['due_date']);
                if ($dueDate === null) {
                    $errors['due_date'] = 'due_date must be a valid date or datetime string.';
                } else {
                    $fields[] = 'due_date = :due_date';
                    $params[':due_date'] = $dueDate;
                }
            }
        }

        if (array_key_exists('estimated_hours', $input)) {
            $parsedHours = parseEstimatedHours($input['estimated_hours']);
            if ($parsedHours === null) {
                $errors['estimated_hours'] = 'estimated_hours must be an integer between 1 and 500.';
            } else {
                $fields[] = 'estimated_hours = :estimated_hours';
                $params[':estimated_hours'] = $parsedHours;
            }
        }

        if (array_key_exists('status', $input)) {
            $status = trim((string) $input['status']);
            if (!in_array($status, ALLOWED_ASSIGNMENT_STATUSES, true)) {
                $errors['status'] = 'Status must be one of: pending, completed.';
            } else {
                $fields[] = 'status = :status';
                $params[':status'] = $status;
            }
        }

        if (!empty($errors)) {
            sendError('Validation failed.', 422, $errors);
        }

        if (empty($fields)) {
            sendError('No valid fields provided for update.', 400);
        }

        $sql = 'UPDATE assignments SET ' . implode(', ', $fields) . ' WHERE assignment_id = :assignment_id AND user_id = :user_id';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $updated = fetchAssignmentById($pdo, $id, $userId);
        sendJson([
            'success' => true,
            'message' => 'Assignment updated.',
            'data' => $updated,
        ]);
    }

    if ($method === 'DELETE') {
        $id = resolveRequestId($input, 'assignment_id');
        if ($id === null) {
            sendError('A valid assignment_id is required.', 400);
        }

        $stmt = $pdo->prepare('DELETE FROM assignments WHERE assignment_id = :assignment_id AND user_id = :user_id');
        $stmt->execute([
            ':assignment_id' => $id,
            ':user_id' => $userId,
        ]);

        if ($stmt->rowCount() === 0) {
            sendError('Assignment not found.', 404);
        }

        sendJson([
            'success' => true,
            'message' => 'Assignment deleted.',
        ]);
    }
} catch (PDOException $e) {
    sendError('Database operation failed.', 500);
}
