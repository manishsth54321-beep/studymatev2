<?php
declare(strict_types=1);

use StudyMate\Core\Env;

return [
    'debug' => filter_var(Env::get('APP_DEBUG', 'false'), FILTER_VALIDATE_BOOLEAN),

    'jwt' => [
        'secret' => Env::get('JWT_SECRET', ''),
        'ttl'    => (int) Env::get('JWT_TTL_SECONDS', (string) (60 * 60 * 24 * 30)),
    ],

    'cors' => [
        'allowed_origin' => Env::get('CORS_ALLOWED_ORIGIN', '*'),
    ],
];
