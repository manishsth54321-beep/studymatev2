<?php
declare(strict_types=1);

require_once __DIR__ . '/../config/db.php';

requireMethod(['POST']);
$input = getJsonInput();

$email = strtolower(trim((string) ($input['email'] ?? '')));
$password = (string) ($input['password'] ?? '');

if ($email === '' || $password === '') {
    sendError('Email and password are required.', 422);
}

$pdo = getDbConnection();

try {
    $stmt = $pdo->prepare(
        'SELECT user_id, name, email, password_hash FROM users WHERE email = :email LIMIT 1'
    );
    $stmt->execute([':email' => $email]);
    $user = $stmt->fetch();

    if (!$user || !password_verify($password, $user['password_hash'])) {
        sendError('Invalid email or password.', 401);
    }

    $userId = (int) $user['user_id'];
    $token = generateJwtToken($userId, $user['name'], $user['email']);

    sendJson([
        'success' => true,
        'message' => 'Login successful.',
        'user_id' => $userId,
        'token' => $token,
        'user' => [
            'user_id' => $userId,
            'name' => $user['name'],
            'email' => $user['email'],
        ],
    ], 200);
} catch (PDOException $e) {
    sendError('Failed to authenticate user.', 500);
}
