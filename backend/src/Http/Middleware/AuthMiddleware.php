<?php
declare(strict_types=1);

namespace StudyMate\Http\Middleware;

use StudyMate\Core\Jwt;
use StudyMate\Core\Request;
use StudyMate\Exceptions\ApiException;
use StudyMate\Repositories\UserRepository;

/**
 * Requires a valid Bearer JWT and attaches the user to the request.
 */
final class AuthMiddleware
{
    public function handle(Request $request): void
    {
        $token = $request->bearerToken();
        if ($token === null) {
            throw new ApiException('Missing or invalid Authorization header.', 401);
        }

        $claims = Jwt::verify($token);
        if ($claims === null || !isset($claims['user_id'])) {
            throw new ApiException('Unauthorized: invalid or expired token.', 401);
        }

        $user = (new UserRepository())->findPublicById((int) $claims['user_id']);
        if ($user === null) {
            throw new ApiException('Unauthorized: user account no longer exists.', 401);
        }

        $request->setUser($user);
    }
}
