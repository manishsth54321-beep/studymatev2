import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../local/session_store.dart';
import '../models/user.dart';

/// Login, registration and session handling.
class AuthRepository {
  final ApiClient _client;
  final SessionStore _session;

  const AuthRepository(this._client, this._session);

  Future<AuthSession?> restoreSession() => _session.restore();

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      ApiConfig.login,
      authenticated: false,
      body: {
        'email': email.trim(),
        'password': password,
      },
    );
    return _startSession(data);
  }

  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      ApiConfig.register,
      authenticated: false,
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
    return _startSession(data);
  }

  Future<void> logout() => _session.clear();

  Future<AuthSession> _startSession(Map<String, dynamic> data) async {
    final token = (data['token'] ?? '').toString();
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _session.save(token, user);
    return AuthSession(token: token, user: user);
  }
}
