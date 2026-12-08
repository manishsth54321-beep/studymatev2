<?php
declare(strict_types=1);

// JSON & CORS headers for mobile & local development clients
if (!headers_sent()) {
    header('Content-Type: application/json; charset=utf-8');
    header('Access-Control-Allow-Origin: *');
    header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');
}

// Handle CORS preflight requests
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

const STUDYMATE_JWT_SECRET = 'StudyMate_BCA6_HMAC_SHA256_Secret_Key_2026';
const STUDYMATE_JWT_TTL_SECONDS = 60 * 60 * 24 * 30; // 30 days

/**
 * Create and return a shared PDO MySQL connection to studymate_db.
 */
function getDbConnection(): PDO
{
    static $pdo = null;

    if ($pdo instanceof PDO) {
        return $pdo;
    }

    $host = getenv('DB_HOST') ?: 'localhost';
    $port = getenv('DB_PORT') ?: '3306';
    $dbName = getenv('DB_NAME') ?: 'studymate_db';
    $username = getenv('DB_USER') ?: 'root';
    $password = getenv('DB_PASS') !== false ? getenv('DB_PASS') : '';

    $dsn = sprintf('mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4', $host, $port, $dbName);

    try {
        $pdo = new PDO($dsn, $username, $password, [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
        ]);
    } catch (PDOException $e) {
        sendError('Database connection failed. Ensure MySQL is running and studymate_db is imported.', 500);
    }

    return $pdo;
}

/**
 * Send a JSON response and terminate execution.
 */
function sendJson(array $data, int $statusCode = 200): void
{
    http_response_code($statusCode);
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

/**
 * Send a standardized JSON error response and terminate execution.
 */
function sendError(string $message, int $statusCode = 400, array $errors = []): void
{
    $payload = [
        'success' => false,
        'error' => $message,
    ];

    if (!empty($errors)) {
        $payload['details'] = $errors;
    }

    sendJson($payload, $statusCode);
}

/**
 * Enforce allowed HTTP methods and return the uppercase request method.
 */
function requireMethod(array $allowedMethods): string
{
    $method = strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
    if (!in_array($method, $allowedMethods, true)) {
        header('Allow: ' . implode(', ', $allowedMethods));
        sendError('Method not allowed.', 405);
    }

    return $method;
}

/**
 * Parse JSON request body (falling back to $_POST for form submissions).
 */
function getJsonInput(): array
{
    $raw = file_get_contents('php://input');
    if ($raw === false || trim($raw) === '') {
        return is_array($_POST) ? $_POST : [];
    }

    $decoded = json_decode($raw, true);
    if (json_last_error() !== JSON_ERROR_NONE || !is_array($decoded)) {
        sendError('Invalid JSON request body.', 400);
    }

    return $decoded;
}

/**
 * URL-safe Base64 encoding without padding.
 */
function base64UrlEncode(string $data): string
{
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

/**
 * URL-safe Base64 decoding.
 */
function base64UrlDecode(string $data): string|false
{
    $remainder = strlen($data) % 4;
    if ($remainder > 0) {
        $data .= str_repeat('=', 4 - $remainder);
    }
    return base64_decode(strtr($data, '-_', '+/'), true);
}

/**
 * Generate a stateless HMAC-SHA256 JWT token for an authenticated user.
 */
function generateJwtToken(int $userId, string $name, string $email): string
{
    $now = time();
    $header = base64UrlEncode(json_encode([
        'alg' => 'HS256',
        'typ' => 'JWT',
    ], JSON_THROW_ON_ERROR));

    $payload = base64UrlEncode(json_encode([
        'sub' => $userId,
        'user_id' => $userId,
        'name' => $name,
        'email' => $email,
        'iat' => $now,
        'exp' => $now + STUDYMATE_JWT_TTL_SECONDS,
    ], JSON_THROW_ON_ERROR));

    $secret = getenv('JWT_SECRET') ?: STUDYMATE_JWT_SECRET;
    $signature = base64UrlEncode(
        hash_hmac('sha256', $header . '.' . $payload, $secret, true)
    );

    return $header . '.' . $payload . '.' . $signature;
}

/**
 * Verify an HMAC-SHA256 JWT token and return its decoded payload, or null.
 */
function verifyJwtToken(string $token): ?array
{
    $parts = explode('.', $token);
    if (count($parts) !== 3) {
        return null;
    }

    [$headerB64, $payloadB64, $sigB64] = $parts;
    $secret = getenv('JWT_SECRET') ?: STUDYMATE_JWT_SECRET;
    $expectedSig = base64UrlEncode(
        hash_hmac('sha256', $headerB64 . '.' . $payloadB64, $secret, true)
    );

    if (!hash_equals($expectedSig, $sigB64)) {
        return null;
    }

    $payloadJson = base64UrlDecode($payloadB64);
    if ($payloadJson === false) {
        return null;
    }

    $payload = json_decode($payloadJson, true);
    if (!is_array($payload)) {
        return null;
    }

    if (isset($payload['exp']) && (int) $payload['exp'] < time()) {
        return null;
    }

    return $payload;
}

/**
 * Extract Bearer token from the Authorization header.
 */
function getBearerToken(): ?string
{
    $header = $_SERVER['HTTP_AUTHORIZATION']
        ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
        ?? '';

    if ($header === '' && function_exists('apache_request_headers')) {
        $headers = apache_request_headers();
        foreach ($headers as $key => $value) {
            if (strcasecmp((string) $key, 'Authorization') === 0) {
                $header = (string) $value;
                break;
            }
        }
    }

    if (preg_match('/^\s*Bearer\s+([A-Za-z0-9._-]+)\s*$/i', $header, $matches)) {
        return $matches[1];
    }

    return null;
}

/**
 * Authenticate the current request via Bearer JWT and return the verified user row.
 */
function requireAuth(PDO $pdo): array
{
    $token = getBearerToken();
    if ($token === null) {
        sendError('Missing or invalid Authorization header.', 401);
    }

    $claims = verifyJwtToken($token);
    if ($claims === null || !isset($claims['user_id'])) {
        sendError('Unauthorized: invalid or expired token.', 401);
    }

    $stmt = $pdo->prepare(
        'SELECT user_id, name, email FROM users WHERE user_id = :user_id LIMIT 1'
    );
    $stmt->execute([':user_id' => (int) $claims['user_id']]);
    $user = $stmt->fetch();

    if (!$user) {
        sendError('Unauthorized: user account no longer exists.', 401);
    }

    return [
        'user_id' => (int) $user['user_id'],
        'name' => $user['name'],
        'email' => $user['email'],
    ];
}

/**
 * Parse a strictly positive integer from mixed input.
 */
function parsePositiveInt(mixed $value): ?int
{
    if (is_int($value)) {
        return $value > 0 ? $value : null;
    }

    if (is_string($value) && preg_match('/^[1-9]\d*$/', trim($value))) {
        return (int) trim($value);
    }

    return null;
}

/**
 * Extract resource ID from query parameter (?id=) or request payload.
 */
function resolveRequestId(array $input = [], string $bodyKey = 'id'): ?int
{
    if (isset($_GET['id'])) {
        return parsePositiveInt($_GET['id']);
    }

    if (isset($_GET[$bodyKey])) {
        return parsePositiveInt($_GET[$bodyKey]);
    }

    if (isset($input[$bodyKey])) {
        return parsePositiveInt($input[$bodyKey]);
    }

    if (isset($input['id'])) {
        return parsePositiveInt($input['id']);
    }

    return null;
}

/**
 * Parse a date/datetime string into MySQL DATETIME format (Y-m-d H:i:s), or null.
 */
function normalizeDateTime(string $value): ?string
{
    $trimmed = trim($value);
    if ($trimmed === '') {
        return null;
    }

    try {
        $dt = new DateTimeImmutable($trimmed);
        return $dt->format('Y-m-d H:i:s');
    } catch (Exception $e) {
        return null;
    }
}

/**
 * Parse a date string into MySQL DATE format (Y-m-d), or null.
 */
function normalizeDate(string $value): ?string
{
    $trimmed = trim($value);
    if ($trimmed === '') {
        return null;
    }

    try {
        $dt = new DateTimeImmutable($trimmed);
        return $dt->format('Y-m-d');
    } catch (Exception $e) {
        return null;
    }
}

/**
 * Verify that a record exists and is owned by the given user.
 */
function verifyOwnedRecord(PDO $pdo, string $table, int $recordId, int $userId): bool
{
    $primaryKeys = [
        'subjects' => 'subject_id',
        'assignments' => 'assignment_id',
        'study_sessions' => 'session_id',
    ];

    if (!isset($primaryKeys[$table])) {
        return false;
    }

    $pk = $primaryKeys[$table];
    $stmt = $pdo->prepare("SELECT 1 FROM {$table} WHERE {$pk} = :id AND user_id = :user_id LIMIT 1");
    $stmt->execute([
        ':id' => $recordId,
        ':user_id' => $userId,
    ]);

    return (bool) $stmt->fetchColumn();
}
