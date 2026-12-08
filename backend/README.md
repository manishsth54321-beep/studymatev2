# StudyMate API (backend)

Plain **PHP 8.1+ / MySQL** REST API. No framework and no Composer, so it runs on a stock XAMPP install,
but the code is layered like a framework app (router, controllers, repositories) so it is easy to extend.

## Folder structure

```
backend/
├── public/               Web root. index.php is the single entry point (front controller)
├── routes/api.php        Every endpoint, in one readable file
├── src/
│   ├── Core/             Framework-ish plumbing: Router, Request, Response, Database, Jwt, Config, Env
│   ├── Http/
│   │   ├── Controllers/  Validate input -> call repositories -> return a Response
│   │   └── Middleware/   AuthMiddleware (Bearer JWT)
│   ├── Repositories/     ALL SQL lives here. One class per table
│   ├── Support/          Validator helpers
│   └── Exceptions/       ApiException (-> JSON error)
├── config/               app.php, database.php (read from environment variables)
├── database/schema.sql   MySQL schema
├── bootstrap/autoload.php
├── tests/smoke_test.php  End-to-end API test
├── .env.example          Copy to .env
├── Dockerfile / docker-compose.yml
└── .htaccess             Lets you drop the whole folder into XAMPP htdocs
```

Request flow: `public/index.php` -> `Router` -> `AuthMiddleware` -> `Controller` -> `Repository` -> MySQL.

**Adding a feature** (e.g. notes): create `NoteRepository`, `NoteController`, add the routes in `routes/api.php`,
add a table in `database/schema.sql`. Nothing else changes.

## Run it

### Option A: XAMPP
1. Copy this folder to `C:\xampp\htdocs\studymate`.
2. Import `database/schema.sql` in phpMyAdmin.
3. Copy `.env.example` to `.env` and set `JWT_SECRET` (and `DB_PASS` if your MySQL has a password).
4. Check: `http://localhost/studymate/api/v1/health`

### Option B: PHP built-in server (quickest)
```bash
mysql -uroot < database/schema.sql
cp .env.example .env            # set JWT_SECRET
php -S 0.0.0.0:8000 -t public
# http://localhost:8000/api/v1/health
```

### Option C: Docker (untested in the refactor environment, check on first run)
```bash
JWT_SECRET=$(php -r "echo bin2hex(random_bytes(32));") docker compose up --build
# http://localhost:8080/api/v1/health
```

## Test
```bash
php tests/smoke_test.php http://localhost:8000/api/v1
```

## API (base path `/api/v1`)

All routes except `health`, `auth/register`, `auth/login` need `Authorization: Bearer <token>`.
Every response has `success: true|false`; errors have `error` (and `details` for field errors).

| Method | Path | Notes |
|---|---|---|
| GET | `/health` | liveness check |
| POST | `/auth/register` | `name, email, password` -> `token, user` |
| POST | `/auth/login` | `email, password` -> `token, user` |
| GET / POST | `/subjects` | |
| GET / PUT, PATCH / DELETE | `/subjects/{id}` | |
| GET / POST | `/assignments` | filters: `?subject_id=&status=pending\|completed` |
| GET / PUT, PATCH / DELETE | `/assignments/{id}` | |
| GET / POST | `/study-sessions` | filters: `?subject_id=&from=&to=`; returns `summary` + `subject_totals` |
| GET / DELETE | `/study-sessions/{id}` | |

## Configuration (`.env`)

| Variable | Purpose |
|---|---|
| `JWT_SECRET` | **Required.** Signs login tokens. The API refuses to issue tokens without it |
| `DB_HOST/PORT/NAME/USER/PASS` | Database connection |
| `APP_DEBUG` | `true` shows real error text in 500 responses (development only) |
| `CORS_ALLOWED_ORIGIN` | Allowed browser origin (default `*`) |
