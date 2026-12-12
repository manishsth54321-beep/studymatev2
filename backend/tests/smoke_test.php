<?php
declare(strict_types=1);

/**
 * End-to-end smoke test for the StudyMate API.
 *
 *   php -S localhost:8000 -t public            (in one terminal, with .env + DB ready)
 *   php tests/smoke_test.php http://localhost:8000/api/v1
 *
 * Creates a throw-away user and exercises every endpoint. Exit code 0 = all passed.
 */

$base = rtrim($argv[1] ?? 'http://localhost:8000/api/v1', '/');
$passed = 0;
$failed = 0;

function call(string $method, string $url, ?array $body = null, ?string $token = null): array
{
    $headers = ['Content-Type: application/json', 'Accept: application/json'];
    if ($token !== null) {
        $headers[] = 'Authorization: Bearer ' . $token;
    }

    $context = stream_context_create(['http' => [
        'method'        => $method,
        'header'        => implode("\r\n", $headers),
        'content'       => $body !== null ? json_encode($body) : '',
        'ignore_errors' => true,
    ]]);

    $raw = (string) file_get_contents($url, false, $context);
    preg_match('#HTTP/\S+\s+(\d{3})#', $http_response_header[0] ?? '', $m);

    return ['status' => (int) ($m[1] ?? 0), 'json' => json_decode($raw, true) ?? [], 'raw' => $raw];
}

function check(string $label, bool $ok, string $detail = ''): void
{
    global $passed, $failed;
    if ($ok) {
        $passed++;
        echo "  PASS  $label\n";
    } else {
        $failed++;
        echo "  FAIL  $label  $detail\n";
    }
}

$email = 'smoke_' . bin2hex(random_bytes(4)) . '@example.com';

echo "Health / routing\n";
$r = call('GET', "$base/health");
check('GET /health -> 200', $r['status'] === 200 && ($r['json']['status'] ?? '') === 'ok');
$r = call('GET', "$base/nope");
check('unknown route -> 404', $r['status'] === 404);
$r = call('DELETE', "$base/auth/login");
check('wrong method -> 405', $r['status'] === 405);
$r = call('GET', "$base/subjects");
check('no token -> 401', $r['status'] === 401);
$r = call('GET', "$base/subjects", null, 'not.a.token');
check('bad token -> 401', $r['status'] === 401);

echo "Auth\n";
$r = call('POST', "$base/auth/register", ['name' => '', 'email' => 'x', 'password' => '1']);
check('register invalid -> 422 with details', $r['status'] === 422 && isset($r['json']['details']['email']));
$r = call('POST', "$base/auth/register", ['name' => 'Smoke Tester', 'email' => $email, 'password' => 'secret123']);
check('register -> 201 + token', $r['status'] === 201 && !empty($r['json']['token']));
check('register user has numeric id (Flutter UserModel needs it)', is_int($r['json']['user']['id'] ?? null));
$token = $r['json']['token'] ?? '';
$r = call('POST', "$base/auth/register", ['name' => 'Smoke Tester', 'email' => $email, 'password' => 'secret123']);
check('duplicate email -> 409', $r['status'] === 409);
$r = call('POST', "$base/auth/login", ['email' => $email, 'password' => 'wrong']);
check('wrong password -> 401', $r['status'] === 401);
$r = call('POST', "$base/auth/login", ['email' => $email, 'password' => 'secret123']);
check('login -> 200 + token', $r['status'] === 200 && !empty($r['json']['token']));
$token = $r['json']['token'] ?? $token;

echo "Subjects\n";
$r = call('POST', "$base/subjects", ['name' => '', 'code' => ''], $token);
check('create invalid -> 422', $r['status'] === 422);
$r = call('POST', "$base/subjects", ['name' => 'Data Structures', 'code' => 'cs201', 'description' => 'DSA'], $token);
check('create -> 201, code uppercased', $r['status'] === 201 && ($r['json']['data']['code'] ?? '') === 'CS201');
$subjectId = (int) ($r['json']['data']['subject_id'] ?? 0);
check('subject JSON has id == subject_id', ($r['json']['data']['id'] ?? -1) === $subjectId && $subjectId > 0);
$r = call('GET', "$base/subjects", null, $token);
check('list -> 1 subject', $r['status'] === 200 && count($r['json']['data'] ?? []) === 1);
$r = call('GET', "$base/subjects/$subjectId", null, $token);
check('show -> 200', $r['status'] === 200 && ($r['json']['data']['name'] ?? '') === 'Data Structures');
$r = call('PATCH', "$base/subjects/$subjectId", ['name' => 'DSA Renamed'], $token);
check('patch -> 200', $r['status'] === 200 && ($r['json']['data']['name'] ?? '') === 'DSA Renamed');
$r = call('PUT', "$base/subjects/$subjectId", [], $token);
check('update with no fields -> 400', $r['status'] === 400);
$r = call('GET', "$base/subjects/999999", null, $token);
check('show missing -> 404', $r['status'] === 404);

echo "Assignments\n";
$r = call('POST', "$base/assignments", ['subject_id' => $subjectId, 'title' => ''], $token);
check('create invalid -> 422', $r['status'] === 422);
$r = call('POST', "$base/assignments", ['subject_id' => 999999, 'title' => 'X'], $token);
check('foreign/missing subject -> 422', $r['status'] === 422 && isset($r['json']['details']['subject_id']));
$r = call('POST', "$base/assignments", [
    'subject_id' => $subjectId, 'title' => 'Heap lab', 'estimated_hours' => 3, 'due_date' => '2030-01-15 18:00:00',
], $token);
check('create -> 201', $r['status'] === 201 && ($r['json']['data']['estimated_hours'] ?? 0) === 3);
$assignmentId = (int) ($r['json']['data']['assignment_id'] ?? 0);
check('assignment JSON has id == assignment_id', ($r['json']['data']['id'] ?? -1) === $assignmentId && $assignmentId > 0);
$r = call('GET', "$base/assignments?status=pending&subject_id=$subjectId", null, $token);
check('list with filters -> 1', $r['status'] === 200 && count($r['json']['data'] ?? []) === 1);
$r = call('GET', "$base/assignments?status=bogus", null, $token);
check('bad status filter -> 422', $r['status'] === 422);
$r = call('PATCH', "$base/assignments/$assignmentId", ['status' => 'completed'], $token);
check('mark completed -> 200', $r['status'] === 200 && ($r['json']['data']['status'] ?? '') === 'completed');
$r = call('PUT', "$base/assignments/$assignmentId", ['due_date' => null], $token);
check('clear due_date -> null', $r['status'] === 200 && array_key_exists('due_date', $r['json']['data'] ?? []) && $r['json']['data']['due_date'] === null);

echo "Study sessions\n";
$r = call('POST', "$base/study-sessions", ['subject_id' => $subjectId, 'duration_minutes' => 0], $token);
check('create invalid -> 422', $r['status'] === 422);
$r = call('POST', "$base/study-sessions", ['subject_id' => $subjectId, 'duration_minutes' => 90], $token);
check('create -> 201 + totals', $r['status'] === 201 && (int) ($r['json']['subject_totals'][0]['total_minutes'] ?? 0) === 90);
$sessionId = (int) ($r['json']['data']['session_id'] ?? 0);
check('session JSON has id == session_id', ($r['json']['data']['id'] ?? -1) === $sessionId && $sessionId > 0);
$r = call('GET', "$base/study-sessions?from=2000-01-01", null, $token);
check('list -> summary 90 min', $r['status'] === 200 && ($r['json']['summary']['total_minutes'] ?? 0) === 90);
$r = call('GET', "$base/subjects/$subjectId", null, $token);
check('subject aggregates updated', ($r['json']['data']['total_study_minutes'] ?? 0) === 90 && ($r['json']['data']['assignment_count'] ?? 0) === 1);
$r = call('DELETE', "$base/study-sessions/$sessionId", null, $token);
check('delete session -> 200', $r['status'] === 200);
$r = call('DELETE', "$base/study-sessions/$sessionId", null, $token);
check('delete again -> 404', $r['status'] === 404);

echo "Data isolation between users\n";
$otherEmail = 'smoke_' . bin2hex(random_bytes(4)) . '@example.com';
$r = call('POST', "$base/auth/register", ['name' => 'Other', 'email' => $otherEmail, 'password' => 'secret123']);
$otherToken = $r['json']['token'] ?? '';
$r = call('GET', "$base/subjects/$subjectId", null, $otherToken);
check("other user can't read my subject -> 404", $r['status'] === 404);
$r = call('DELETE', "$base/assignments/$assignmentId", null, $otherToken);
check("other user can't delete my assignment -> 404", $r['status'] === 404);

echo "Cleanup\n";
$r = call('DELETE', "$base/assignments/$assignmentId", null, $token);
check('delete assignment -> 200', $r['status'] === 200);
$r = call('DELETE', "$base/subjects/$subjectId", null, $token);
check('delete subject -> 200', $r['status'] === 200);

echo "\nPassed: $passed   Failed: $failed\n";
exit($failed === 0 ? 0 : 1);
