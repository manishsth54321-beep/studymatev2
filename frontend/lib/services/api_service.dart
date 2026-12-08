import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/api_config.dart';
import '../models/assignment.dart';
import '../models/study_session.dart';
import '../models/subject.dart';
import '../models/user.dart';

/// Exception thrown when an HTTP or API-level error occurs.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Persisted authentication session returned on startup.
class AuthSession {
  final String token;
  final UserModel user;

  const AuthSession({required this.token, required this.user});
}

/// HTTP client and token session manager for the StudyMate PHP API.
class ApiService {
  static const _tokenKey = 'studymate_api_token';
  static const _userIdKey = 'studymate_user_id';
  static const _userKey = 'studymate_user_json';

  static final DateFormat _mysqlDateTimeFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

  String? _token;
  UserModel? _currentUser;

  String? get token => _token;
  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;

  /// Restores a previously saved token and user profile from [SharedPreferences].
  Future<AuthSession?> restoreSession() async {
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
      await clearSession();
      return null;
    }
  }

  Future<void> _saveSession(String token, UserModel user) async {
    _token = token;
    _currentUser = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setInt(_userIdKey, user.id);
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
  }

  Future<void> clearSession() async {
    _token = null;
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userIdKey);
    await prefs.remove(_userKey);
  }

  Map<String, String> _headers({bool authenticated = true}) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (authenticated && _token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  Future<Map<String, dynamic>> _handleResponse(http.Response response) async {
    Map<String, dynamic> body = {};
    if (response.body.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          body = decoded;
        }
      } catch (_) {
        throw ApiException(
          'Unexpected server response (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
    }

    final isSuccess = response.statusCode >= 200 &&
        response.statusCode < 300 &&
        body['success'] != false;

    if (!isSuccess) {
      String message = (body['error'] ??
              body['message'] ??
              'Request failed (${response.statusCode}).')
          .toString();

      if (body['details'] is Map) {
        final details = (body['details'] as Map).values.join(' ');
        if (details.isNotEmpty) {
          message = details;
        }
      }

      if (response.statusCode == 401) {
        await clearSession();
      }

      throw ApiException(message, statusCode: response.statusCode);
    }

    return body;
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() requestFn,
  ) async {
    try {
      final response = await requestFn().timeout(ApiConfig.requestTimeout);
      return await _handleResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Connection timed out. Make sure the PHP backend is running.',
      );
    } on SocketException {
      throw const ApiException(
        'Cannot reach server at ${ApiConfig.baseUrl}. Check your network or XAMPP server.',
      );
    } catch (e) {
      throw ApiException('Network error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Authentication
  // ---------------------------------------------------------------------------

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _send(
      () => http.post(
        Uri.parse(ApiConfig.login),
        headers: _headers(authenticated: false),
        body: jsonEncode({
          'email': email.trim(),
          'password': password,
        }),
      ),
    );

    final token = (data['token'] ?? '').toString();
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession(token, user);
    return AuthSession(token: token, user: user);
  }

  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _send(
      () => http.post(
        Uri.parse(ApiConfig.register),
        headers: _headers(authenticated: false),
        body: jsonEncode({
          'name': name.trim(),
          'email': email.trim(),
          'password': password,
        }),
      ),
    );

    final token = (data['token'] ?? '').toString();
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _saveSession(token, user);
    return AuthSession(token: token, user: user);
  }

  Future<void> logout() => clearSession();

  // ---------------------------------------------------------------------------
  // Subjects CRUD
  // ---------------------------------------------------------------------------

  Future<List<SubjectModel>> getSubjects() async {
    final data = await _send(
      () => http.get(Uri.parse(ApiConfig.subjects), headers: _headers()),
    );
    final rows = (data['data'] as List?) ?? const [];
    return rows
        .map((e) => SubjectModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SubjectModel> createSubject({
    required String name,
    String? code,
    String color = '#4F46E5',
    String? description,
  }) async {
    final data = await _send(
      () => http.post(
        Uri.parse(ApiConfig.subjects),
        headers: _headers(),
        body: jsonEncode({
          'name': name.trim(),
          'code': code?.trim(),
          'color': color,
          'description': description?.trim(),
        }),
      ),
    );
    return SubjectModel.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<SubjectModel> updateSubject({
    required int id,
    required String name,
    String? code,
    String color = '#4F46E5',
    String? description,
  }) async {
    final data = await _send(
      () => http.put(
        Uri.parse('${ApiConfig.subjects}?id=$id'),
        headers: _headers(),
        body: jsonEncode({
          'id': id,
          'name': name.trim(),
          'code': code?.trim(),
          'color': color,
          'description': description?.trim(),
        }),
      ),
    );
    return SubjectModel.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<void> deleteSubject(int id) async {
    await _send(
      () => http.delete(
        Uri.parse('${ApiConfig.subjects}?id=$id'),
        headers: _headers(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Assignments CRUD
  // ---------------------------------------------------------------------------

  Future<List<Assignment>> getAssignments({
    int? subjectId,
    String? status,
    String? priority,
  }) async {
    final query = <String, String>{};
    if (subjectId != null) query['subject_id'] = subjectId.toString();
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (priority != null && priority.isNotEmpty) query['priority'] = priority;

    final uri = Uri.parse(ApiConfig.assignments).replace(
      queryParameters: query.isEmpty ? null : query,
    );

    final data = await _send(() => http.get(uri, headers: _headers()));
    final rows = (data['data'] as List?) ?? const [];
    return rows
        .map((e) => Assignment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Assignment> createAssignment({
    required int subjectId,
    required String title,
    String? description,
    DateTime? dueDate,
    double estimatedHours = 1.0,
    String status = 'pending',
    String priority = 'medium',
  }) async {
    final data = await _send(
      () => http.post(
        Uri.parse(ApiConfig.assignments),
        headers: _headers(),
        body: jsonEncode({
          'subject_id': subjectId,
          'title': title.trim(),
          'description': description?.trim(),
          'due_date':
              dueDate != null ? _mysqlDateTimeFormat.format(dueDate) : null,
          'estimated_hours': estimatedHours,
          'status': status,
          'priority': priority,
        }),
      ),
    );
    return Assignment.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<Assignment> updateAssignment({
    required int id,
    int? subjectId,
    String? title,
    String? description,
    DateTime? dueDate,
    bool updateDueDate = false,
    double? estimatedHours,
    String? status,
    String? priority,
  }) async {
    final payload = <String, dynamic>{'id': id};
    if (subjectId != null) payload['subject_id'] = subjectId;
    if (title != null) payload['title'] = title.trim();
    if (description != null) payload['description'] = description.trim();
    if (updateDueDate) {
      payload['due_date'] =
          dueDate != null ? _mysqlDateTimeFormat.format(dueDate) : null;
    }
    if (estimatedHours != null) payload['estimated_hours'] = estimatedHours;
    if (status != null) payload['status'] = status;
    if (priority != null) payload['priority'] = priority;

    final data = await _send(
      () => http.put(
        Uri.parse('${ApiConfig.assignments}?id=$id'),
        headers: _headers(),
        body: jsonEncode(payload),
      ),
    );
    return Assignment.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<void> deleteAssignment(int id) async {
    await _send(
      () => http.delete(
        Uri.parse('${ApiConfig.assignments}?id=$id'),
        headers: _headers(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Study Sessions CRUD
  // ---------------------------------------------------------------------------

  Future<List<StudySession>> getStudySessions({
    int? subjectId,
    int? assignmentId,
  }) async {
    final query = <String, String>{};
    if (subjectId != null) query['subject_id'] = subjectId.toString();
    if (assignmentId != null) query['assignment_id'] = assignmentId.toString();

    final uri = Uri.parse(ApiConfig.studySessions).replace(
      queryParameters: query.isEmpty ? null : query,
    );

    final data = await _send(() => http.get(uri, headers: _headers()));
    final rows = (data['data'] as List?) ?? const [];
    return rows
        .map((e) => StudySession.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<StudySession> createStudySession({
    int? subjectId,
    int? assignmentId,
    String? title,
    required int durationMinutes,
    required DateTime startedAt,
    DateTime? endedAt,
    String? notes,
  }) async {
    final data = await _send(
      () => http.post(
        Uri.parse(ApiConfig.studySessions),
        headers: _headers(),
        body: jsonEncode({
          'subject_id': subjectId,
          'assignment_id': assignmentId,
          'title': title?.trim(),
          'duration_minutes': durationMinutes,
          'started_at': _mysqlDateTimeFormat.format(startedAt),
          'ended_at':
              endedAt != null ? _mysqlDateTimeFormat.format(endedAt) : null,
          'notes': notes?.trim(),
        }),
      ),
    );
    return StudySession.fromJson(data['data'] as Map<String, dynamic>);
  }

  Future<void> deleteStudySession(int id) async {
    await _send(
      () => http.delete(
        Uri.parse('${ApiConfig.studySessions}?id=$id'),
        headers: _headers(),
      ),
    );
  }
}
