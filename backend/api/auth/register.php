<?php
declare(strict_types=1);

require_once __DIR__ . '/../config/db.php';

requireMethod(['POST']);
$input = getJsonInput();

$name = trim((string) ($input['name'] ?? ''));
$email = strtolower(trim((string) ($input['email'] ?? '')));
$password = (string) ($input['password'] ?? '');

$errors = [];
if ($name === '' || mb_strlen($name) > 100) {
    $errors['name'] = 'Name is required and must be at most 100 characters.';
}
if ($email === '' || filter_var($email, FILTER_VALIDATE_EMAIL) === false || mb_strlen($email) > 150) {
    $errors['email'] = 'A valid email address (max 150 chars) is required.';
}
if (strlen($password) < 6) {
    $errors['password'] = 'Password must be at least 6 characters long.';
}

if (!empty($errors)) {
    sendError('Validation failed.', 422, $errors);
}

$pdo = getDbConnection();

try {
    $checkStmt = $pdo->prepare('SELECT user_id FROM users WHERE email = :email LIMIT 1');
    $checkStmt->execute([':email' => $email]);
    if ($checkStmt->fetchColumn()) {
        sendError('An account with this email already exists.', 409);
    }

    $passwordHash = password_hash($password, PASSWORD_DEFAULT);

    $insertStmt = $pdo->prepare(
        'INSERT INTO users (name, email, password_hash) VALUES (:name, :email, :password_hash)'
    );
    $insertStmt->execute([
        ':name' => $name,
        ':email' => $email,
        ':password_hash' => $passwordHash,
    ]);

    $userId = (int) $pdo->lastInsertId();
    $token = generateJwtToken($userId, $name, $email);

    sendJson([
        'success' => true,
        'message' => 'Registration successful.',
        'user_id' => $userId,
        'token' => $token,
        'user' => [
            'user_id' => $userId,
            'name' => $name,
            'email' => $email,
        ],
    ], 201);
} catch (PDOException $e) {
    sendError('Failed to register user.', 500);
}
