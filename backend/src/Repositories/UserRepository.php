<?php
declare(strict_types=1);

namespace StudyMate\Repositories;

final class UserRepository extends Repository
{
    protected function table(): string
    {
        return 'users';
    }

    protected function primaryKey(): string
    {
        return 'user_id';
    }

    /** @return array{user_id:string,name:string,email:string,password_hash:string}|null */
    public function findByEmail(string $email): ?array
    {
        $stmt = $this->pdo->prepare(
            'SELECT user_id, name, email, password_hash FROM users WHERE email = :email LIMIT 1'
        );
        $stmt->execute([':email' => $email]);

        return $stmt->fetch() ?: null;
    }

    /** @return array{user_id:int,name:string,email:string}|null */
    public function findPublicById(int $userId): ?array
    {
        $stmt = $this->pdo->prepare('SELECT user_id, name, email FROM users WHERE user_id = :id LIMIT 1');
        $stmt->execute([':id' => $userId]);
        $row = $stmt->fetch();

        if (!$row) {
            return null;
        }

        return [
            'user_id' => (int) $row['user_id'],
            'name'    => $row['name'],
            'email'   => $row['email'],
        ];
    }

    public function emailExists(string $email): bool
    {
        $stmt = $this->pdo->prepare('SELECT user_id FROM users WHERE email = :email LIMIT 1');
        $stmt->execute([':email' => $email]);

        return (bool) $stmt->fetchColumn();
    }

    public function create(string $name, string $email, string $passwordHash): int
    {
        $stmt = $this->pdo->prepare(
            'INSERT INTO users (name, email, password_hash) VALUES (:name, :email, :password_hash)'
        );
        $stmt->execute([':name' => $name, ':email' => $email, ':password_hash' => $passwordHash]);

        return $this->lastInsertId();
    }
}
