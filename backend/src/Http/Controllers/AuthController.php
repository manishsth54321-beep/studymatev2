<?php
declare(strict_types=1);

namespace StudyMate\Http\Controllers;

use StudyMate\Core\Jwt;
use StudyMate\Core\Request;
use StudyMate\Core\Response;
use StudyMate\Exceptions\ApiException;
use StudyMate\Repositories\UserRepository;

final class AuthController
{
    private UserRepository $users;

    public function __construct(?UserRepository $users = null)
    {
        $this->users = $users ?? new UserRepository();
    }

    /** @param array<string, int> $params */
    public function register(Request $request, array $params = []): Response
    {
        $input = $request->json();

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
        if ($errors !== []) {
            throw new ApiException('Validation failed.', 422, $errors);
        }

        if ($this->users->emailExists($email)) {
            throw new ApiException('An account with this email already exists.', 409);
        }

        $userId = $this->users->create($name, $email, password_hash($password, PASSWORD_DEFAULT));

        return Response::json($this->authPayload('Registration successful.', $userId, $name, $email), 201);
    }

    /** @param array<string, int> $params */
    public function login(Request $request, array $params = []): Response
    {
        $input = $request->json();

        $email = strtolower(trim((string) ($input['email'] ?? '')));
        $password = (string) ($input['password'] ?? '');

        if ($email === '' || $password === '') {
            throw new ApiException('Email and password are required.', 422);
        }

        $user = $this->users->findByEmail($email);
        if ($user === null || !password_verify($password, $user['password_hash'])) {
            throw new ApiException('Invalid email or password.', 401);
        }

        return Response::json(
            $this->authPayload('Login successful.', (int) $user['user_id'], $user['name'], $user['email'])
        );
    }

    /** @return array<string, mixed> */
    private function authPayload(string $message, int $userId, string $name, string $email): array
    {
        return [
            'success' => true,
            'message' => $message,
            'user_id' => $userId,
            'token'   => Jwt::issue($userId, $name, $email),
            'user'    => ['id' => $userId, 'user_id' => $userId, 'name' => $name, 'email' => $email],
        ];
    }
}
