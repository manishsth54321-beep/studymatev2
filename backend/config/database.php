<?php
declare(strict_types=1);

use StudyMate\Core\Env;

return [
    'host'     => Env::get('DB_HOST', 'localhost'),
    'port'     => Env::get('DB_PORT', '3306'),
    'name'     => Env::get('DB_NAME', 'studymate_db'),
    'user'     => Env::get('DB_USER', 'root'),
    'password' => Env::get('DB_PASS', ''),
    'charset'  => 'utf8mb4',
];
