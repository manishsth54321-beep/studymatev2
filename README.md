# StudyMate

A student study and assignment manager: subjects, assignment deadlines, a smart study planner and a focus
timer. BCA 6th semester Project II, Kabhre Multiple Campus (Tribhuvan University).

```
studymate/
├── frontend/   Flutter mobile app (Android / iOS)
├── backend/    PHP 8 + MySQL REST API (/api/v1)
└── docs/       Defense documentation
```

- **Frontend:** see [`frontend/README.md`](frontend/README.md)
- **Backend and API reference:** see [`backend/README.md`](backend/README.md)

## Quick start

1. Copy `backend/.env.example` to `backend/.env` and set `JWT_SECRET`. Then `cd backend && docker compose up -d --build` (or use XAMPP / `php -S`, see `backend/README.md`).
2. Check `http://localhost:8080/api/v1/health` returns `"status":"ok"`.
3. In `frontend/`: `flutter pub get`, then `flutter run`.

Real phone instead of the emulator:
`flutter run --dart-define=API_BASE_URL=http://<your-pc-ip>:8080/api/v1`

## What the app does

- Register and log in (JWT)
- Subjects and assignments (CRUD)
- Dashboard: most urgent task, progress, study hours per subject, deadlines due in 48 hours
- Planner: generates a daily study schedule before each deadline and flags assignments that can't fit
- Focus timer that logs study sessions
- Reminders for assignments due within 24 hours

### Data structures and algorithms (written from scratch in `frontend/lib/core/algorithms/`)

| Algorithm | Used for |
|---|---|
| Binary min-heap (earliest deadline first) | Ranking the most urgent task |
| Trie (prefix tree) | Instant assignment search and autocomplete |
| Greedy interval scheduler | Building non-overlapping daily study blocks |
