import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';

/// Persisted authentication session returned on startup.
class AuthSession {
  final String token;
  final UserModel user;

  const AuthSession({required this.token, required this.user});
}

/// Keeps the signed-in user's token and profile in memory and in
/// [SharedPreferences] so the login survives app restarts.
class SessionStore {
  static const _tokenKey = 'studymate_api_token';
  static const _userIdKey = 'studymate_user_id';
  static const _userKey = 'studymate_user_json';

  String? _token;
  UserModel? _currentUser;

  String? get token => _token;
  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;

  /// Restores a previously saved token and user profile.
  Future<AuthSession?> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_tokenKey);
    final savedUserJson = prefs.getString(_userKey);

    if (savedToken == null || savedToken.isEmpty || savedUserJson == null) {
      return null;
    }

    try {
      final decoded = jsonDecode(savedUserJson) as Map<String, dynamic>;
      final user = UserModel.fromJson(decoded);
      _token = savedToken;
      _currentUser = user;
      return AuthSession(token: savedToken, user: user);
    } catch (_) {
      await clear();
      return null;
    }
  }

  Future<void> save(String token, UserModel user) async {
    _token = token;
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setInt(_userIdKey, user.id);
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
  }

  Future<void> clear() async {
    _token = null;
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_userKey);
  }
}
