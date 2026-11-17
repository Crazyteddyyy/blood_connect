import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import 'fake_auth_backend.dart';

/// The pretend login server used for offline work and the tests. The real
/// apps log in through Firebase (see FirebaseAuthBackend).
/// All methods are stubbed — replace the `throw UnimplementedError` bodies
/// with real `_get` / `_post` calls when the backend is ready.
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  final _storage = const FlutterSecureStorage();
  final _client = http.Client();

  /// True: login and sign up use pretend accounts kept on this device.
  /// Used only when no Firebase backend is given. Demo: test@gmail.com /
  /// test1234.
  static const bool useFakeBackend = true;
  late final _fake = FakeAuthBackend(_storage);

  // ─── Auth ──────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    if (useFakeBackend) return _fake.login(email: email, password: password);
    throw UnimplementedError('There is no other backend. Use Firebase.');
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String icNumber,
    required String bloodGroup,
    required String dateOfBirth,
  }) async {
    if (useFakeBackend) {
      return _fake.register({
        'name': name,
        'email': email,
        'phone': phone,
        'icNumber': icNumber,
        'bloodGroup': bloodGroup,
        'dateOfBirth': dateOfBirth,
      }, password);
    }
    throw UnimplementedError('register not wired to backend yet');
  }

  Future<void> forgotPassword({required String email}) async {
    if (useFakeBackend) return _fake.forgotPassword();
    throw UnimplementedError('forgotPassword not wired to backend yet');
  }

  Future<void> logout() async {
    await _storage.delete(key: AppConstants.tokenKey);
    await _storage.delete(key: AppConstants.userKey);
  }

  // ─── Token helpers ─────────────────────────────────────────────────────────

  Future<void> saveToken(String token) async {
    await _storage.write(key: AppConstants.tokenKey, value: token);
  }

  Future<String?> getToken() async {
    return _storage.read(key: AppConstants.tokenKey);
  }

  Future<bool> hasToken() async {
    final token = await _storage.read(key: AppConstants.tokenKey);
    return token != null && token.isNotEmpty;
  }

  Future<void> saveUserData(String json) async {
    await _storage.write(key: AppConstants.userKey, value: json);
  }

  Future<String?> getUserData() async {
    return _storage.read(key: AppConstants.userKey);
  }

  // ─── Internal helpers (ready for backend wiring) ───────────────────────────

  // ignore: unused_element
  Future<Map<String, dynamic>> _get(String path) async {
    final token = await getToken();
    final response = await _client.get(
      Uri.parse('${AppConstants.baseUrl}$path'),
      headers: _headers(token),
    );
    return _handleResponse(response);
  }

  // ignore: unused_element
  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final token = await getToken();
    final response = await _client.post(
      Uri.parse('${AppConstants.baseUrl}$path'),
      headers: _headers(token),
      body: jsonEncode(body),
    );
    return _handleResponse(response);
  }

  Map<String, String> _headers(String? token) => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Map<String, dynamic> _handleResponse(http.Response response) {
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }
    final message = body['message'] as String? ?? 'Something went wrong';
    debugPrint('API error ${response.statusCode}: $message');
    throw ApiException(message, response.statusCode);
  }
}

class ApiException implements Exception {
  final String message;
  final int statusCode;
  const ApiException(this.message, this.statusCode);

  @override
  String toString() => 'ApiException($statusCode): $message';
}
