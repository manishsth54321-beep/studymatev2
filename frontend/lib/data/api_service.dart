import '../core/network/api_client.dart';
import 'local/session_store.dart';
import 'models/user.dart';
import 'repositories/assignment_repository.dart';
import 'repositories/auth_repository.dart';
import 'repositories/study_session_repository.dart';
import 'repositories/subject_repository.dart';

/// Single entry point to the backend, handed to the screens.
///
///   apiService.auth.login(...)
///   apiService.subjects.getAll()
///   apiService.assignments.update(...)
///   apiService.studySessions.create(...)
///
/// To add a feature: create a repository in data/repositories/ and expose it here.
class ApiService {
  final SessionStore session = SessionStore();

  late final ApiClient _client = ApiClient(
    tokenProvider: () => session.token,
    onUnauthorized: session.clear,
  );

  late final AuthRepository auth = AuthRepository(_client, session);
  late final SubjectRepository subjects = SubjectRepository(_client);
  late final AssignmentRepository assignments = AssignmentRepository(_client);
  late final StudySessionRepository studySessions =
      StudySessionRepository(_client);

  String? get token => session.token;
  UserModel? get currentUser => session.currentUser;
  bool get isAuthenticated => session.isAuthenticated;
}
