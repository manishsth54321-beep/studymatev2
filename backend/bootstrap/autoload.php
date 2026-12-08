<?php
declare(strict_types=1);

/**
 * Minimal PSR-4 style autoloader: StudyMate\Foo\Bar  ->  src/Foo/Bar.php
 * (No Composer needed, so the project runs on a plain XAMPP install.)
 */
spl_autoload_register(static function (string $class): void {
    $prefix = 'StudyMate\\';
    if (strncmp($class, $prefix, strlen($prefix)) !== 0) {
        return;
    }

    $relative = substr($class, strlen($prefix));
    $file = dirname(__DIR__) . '/src/' . str_replace('\\', '/', $relative) . '.php';

    if (is_file($file)) {
        require $file;
    }
});
