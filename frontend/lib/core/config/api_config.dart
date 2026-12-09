/// Central configuration for the StudyMate backend API.
///
/// The base URL can be overridden at build/run time, so you never have to edit
/// code to switch between emulator, real phone, or a deployed server:
///
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10/studymate/api/v1
class ApiConfig {
  ApiConfig._();

  /// Default: Android emulator -> Docker backend on the host machine (10.0.2.2 = host localhost, port 8080).
  /// XAMPP instead? Run with --dart-define=API_BASE_URL=http://10.0.2.2/studymate/api/v1
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080/api/v1',
  );

  // Authentication
  static const String login = '$baseUrl/auth/login';
  static const String register = '$baseUrl/auth/register';

  // Resources (append "/<id>" for a single record)
  static const String subjects = '$baseUrl/subjects';
  static const String assignments = '$baseUrl/assignments';
  static const String studySessions = '$baseUrl/study-sessions';

  static const Duration requestTimeout = Duration(seconds: 15);
}
