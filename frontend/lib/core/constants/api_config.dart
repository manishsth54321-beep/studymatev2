/// Central configuration for StudyMate backend API endpoints.
class ApiConfig {
  ApiConfig._();

  /// Base URL pointing to the local XAMPP/Apache PHP API from Android Emulator.
static const String baseUrl = 'http://127.0.0';






  // Authentication endpoints
  static const String login = '$baseUrl/auth/login.php';
  static const String register = '$baseUrl/auth/register.php';

  // Resource endpoints
  static const String subjects = '$baseUrl/subjects/index.php';
  static const String assignments = '$baseUrl/assignments/index.php';
  static const String studySessions = '$baseUrl/study_sessions/index.php';

  static const Duration requestTimeout = Duration(seconds: 15);
}
