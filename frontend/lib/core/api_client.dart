/*
 * CipherMind API client.
 * Handles JWT auth, token refresh, profile access, and all analysis API calls.
 */

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'constants.dart';

class ApiClient {
  late final Dio _dio;
  final FlutterSecureStorage _storage;

  ApiClient({FlutterSecureStorage? storage, Dio? dio})
      : _storage = storage ?? const FlutterSecureStorage() {
    _dio = dio ??
        Dio(BaseOptions(
          baseUrl: AppConstants.baseUrl,
          connectTimeout: AppConstants.connectTimeout,
          receiveTimeout: AppConstants.receiveTimeout,
          headers: {'Content-Type': 'application/json'},
        ));

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _onRequest,
        onError: _onError,
      ),
    );
  }

  Future<void> _onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.read(key: AppConstants.accessTokenKey);
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  Future<void> _onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final path = err.requestOptions.path;
    final isAuthEndpoint =
        path.contains('/auth/login/') || path.contains('/auth/token/refresh/');
    if (err.response?.statusCode == 401 && !isAuthEndpoint) {
      final refreshed = await _refreshToken();
      if (refreshed) {
        final token = await _storage.read(key: AppConstants.accessTokenKey);
        err.requestOptions.headers['Authorization'] = 'Bearer $token';
        final response = await _dio.fetch(err.requestOptions);
        handler.resolve(response);
        return;
      }
    }
    handler.next(err);
  }

  Future<bool> _refreshToken() async {
    try {
      final refreshToken = await _storage.read(key: AppConstants.refreshTokenKey);
      if (refreshToken == null) return false;
      final response = await _dio.post('/auth/token/refresh/', data: {'refresh': refreshToken});
      await _storage.write(key: AppConstants.accessTokenKey, value: response.data['access']);
      return true;
    } catch (_) {
      await logout();
      return false;
    }
  }

  Future<void> login(String email, String password) async {
    final response = await _dio.post('/auth/login/', data: {
      'email': email,
      'password': password,
    });
    await _storage.write(key: AppConstants.accessTokenKey, value: response.data['access']);
    await _storage.write(key: AppConstants.refreshTokenKey, value: response.data['refresh']);
    await _storage.write(key: AppConstants.userEmailKey, value: email);
  }

  Future<Map<String, dynamic>> register(String email, String username, String password) async {
    final response = await _dio.post('/auth/register/', data: {
      'email': email,
      'username': username,
      'password': password,
      'password2': password,
    });
    await _storage.write(key: AppConstants.accessTokenKey, value: response.data['tokens']['access']);
    await _storage.write(key: AppConstants.refreshTokenKey, value: response.data['tokens']['refresh']);
    await _storage.write(key: AppConstants.userEmailKey, value: email);
    return response.data as Map<String, dynamic>;
  }

  Future<void> logout() async {
    final refreshToken = await _storage.read(key: AppConstants.refreshTokenKey);
    if (refreshToken != null) {
      try {
        await _dio.post('/auth/logout/', data: {'refresh': refreshToken});
      } catch (_) {}
    }
    await _storage.deleteAll();
  }

  Future<bool> isAuthenticated() async {
    return await _storage.read(key: AppConstants.accessTokenKey) != null;
  }

  Future<String?> savedEmail() async {
    return _storage.read(key: AppConstants.userEmailKey);
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _dio.get('/auth/profile/');
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> submitAnalysis(String ciphertext) async {
    final response = await _dio.post('/analysis/', data: {'ciphertext': ciphertext});
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getAnalysisJob(String jobId) async {
    final response = await _dio.get('/analysis/$jobId/');
    return response.data as Map<String, dynamic>;
  }

  Future<List<dynamic>> listAnalysisJobs() async {
    final response = await _dio.get('/analysis/list/');
    if (response.data is Map && response.data['results'] != null) {
      return response.data['results'] as List<dynamic>;
    }
    return response.data as List<dynamic>;
  }

  Future<Map<String, dynamic>> playground(String ciphertext) async {
    final response = await _dio.post('/playground/', data: {'ciphertext': ciphertext});
    return response.data as Map<String, dynamic>;
  }

  /// Extracts a human-friendly message from Dio / Django DRF error envelopes.
  static String formatError(Object err) {
    if (err is DioException) {
      if (err.type == DioExceptionType.connectionTimeout ||
          err.type == DioExceptionType.receiveTimeout) {
        return 'Connection timed out while contacting the CipherMind server.';
      }
      if (err.type == DioExceptionType.connectionError) {
        return 'Cannot reach CipherMind API (${AppConstants.baseUrl}). Ensure the backend is running.';
      }
      final data = err.response?.data;
      if (data is Map) {
        final inner = data['error'] is Map ? data['error'] as Map : data;
        final detail = inner['detail'];
        if (detail is String && detail.isNotEmpty) return detail;
        if (detail is Map && detail.isNotEmpty) {
          final first = detail.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
          return first.toString();
        }
      }
      return err.message ?? 'Network request failed (${err.response?.statusCode ?? 'unknown'})';
    }
    return err.toString();
  }
}
