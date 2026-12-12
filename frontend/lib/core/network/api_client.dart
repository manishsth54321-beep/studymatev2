import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'api_exception.dart';

/// Thin JSON-over-HTTP client: adds headers, enforces the timeout and turns
/// every failure into an [ApiException]. It knows nothing about StudyMate's
/// resources, so repositories build on top of it.
class ApiClient {
  /// Returns the current auth token (or null when signed out).
  final String? Function() tokenProvider;

  /// Called when the server answers 401 so the session can be cleared.
  final Future<void> Function()? onUnauthorized;

  const ApiClient({required this.tokenProvider, this.onUnauthorized});

  Future<Map<String, dynamic>> get(
    String url, {
    Map<String, String>? query,
    bool authenticated = true,
  }) {
    final uri = Uri.parse(url).replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
    return _send(() => http.get(uri, headers: _headers(authenticated)));
  }

  Future<Map<String, dynamic>> post(
    String url, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) {
    return _send(
      () => http.post(
        Uri.parse(url),
        headers: _headers(authenticated),
        body: jsonEncode(body ?? const <String, dynamic>{}),
      ),
    );
  }

  Future<Map<String, dynamic>> put(
    String url, {
    Map<String, dynamic>? body,
  }) {
    return _send(
      () => http.put(
        Uri.parse(url),
        headers: _headers(true),
        body: jsonEncode(body ?? const <String, dynamic>{}),
      ),
    );
  }

  Future<Map<String, dynamic>> delete(String url) {
    return _send(() => http.delete(Uri.parse(url), headers: _headers(true)));
  }

  Map<String, String> _headers(bool authenticated) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final token = tokenProvider();
    if (authenticated && token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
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
        'Connection timed out. Make sure the backend server is running.',
      );
    } on SocketException {
      throw const ApiException(
        'Cannot reach server at ${ApiConfig.baseUrl}. Check your network and that the backend is running.',
      );
    } catch (e) {
      throw ApiException('Network error: $e');
    }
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
        await onUnauthorized?.call();
      }

      throw ApiException(message, statusCode: response.statusCode);
    }

    return body;
  }
}
