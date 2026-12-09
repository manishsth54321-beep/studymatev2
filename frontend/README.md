# StudyMate: Flutter app

Material 3 Flutter app for the StudyMate backend. See the [root README](../README.md) for the overview.

## Run

```bash
flutter pub get
flutter run                                   # Android emulator -> Docker backend http://10.0.2.2:8080/api/v1
flutter run --dart-define=API_BASE_URL=http://10.0.2.2/studymate/api/v1      # XAMPP backend instead
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080/api/v1       # real phone (use your PC's IP)
flutter test                                  # algorithm unit tests
```

## Folder structure (feature-first, layered)

```
lib/
├── main.dart                 Entry point (bootstrap only)
├── app/
│   └── app.dart              Root MaterialApp + signed-in / signed-out switch
├── core/                     Shared code with NO knowledge of StudyMate screens or data
│   ├── algorithms/           Min-heap, Trie, Greedy scheduler (pure Dart, unit-tested)
│   ├── config/               ApiConfig (base URL, endpoints, timeout)
│   ├── network/              ApiClient (HTTP, headers, errors) and ApiException
│   ├── services/             NotificationService
│   ├── theme/                AppTheme
│   └── utils/                UI helpers, date formats
├── data/                     Everything that talks to the backend or storage
│   ├── models/               Assignment, SubjectModel, StudySession, UserModel
│   ├── repositories/         One class per resource: auth, subjects, assignments, study sessions
│   ├── local/                SessionStore (token + user in SharedPreferences)
│   └── api_service.dart      Single entry point handed to screens (apiService.subjects.getAll())
└── features/                 One folder per screen / feature
    ├── auth/                 login_screen, register_screen
    ├── home/                 home_shell (bottom navigation + data loading)
    ├── dashboard/
    ├── subjects/
    ├── assignments/
    └── planner/
test/core/algorithms/         Unit tests for the algorithms
```

Dependency direction: `features -> data -> core`. `core` never imports from `data` or `features`.

**Adding a feature** (e.g. notes): add `data/models/note.dart`, `data/repositories/note_repository.dart`
(expose it in `data/api_service.dart`), then `features/notes/notes_screen.dart`.
