import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_client.dart';

/// Pretend auth server for offline work and the tests: Login and Sign up work
/// with no network. Accounts are kept on this device only.
///
/// The real apps use Firebase (see FirebaseAuthBackend). This is used only
/// when no backend is given, which is how the tests run.
class FakeAuthBackend {
  FakeAuthBackend(this._storage);

  final FlutterSecureStorage _storage;
  static const _key = 'fake_accounts';
  static const _delay = Duration(milliseconds: 600);

  /// Works from the first launch.
  static const demoEmail = 'test@gmail.com';
  static const demoPassword = 'test1234';
  static const Map<String, dynamic> _demoUser = {
    'id': 'test-001',
    'name': 'Test User',
    'email': demoEmail,
    'phone': '011-23456789',
    'icNumber': '000101101234',
    'bloodGroup': 'O+',
    'dateOfBirth': '2000-01-01',
    'role': 'donor',
    'isEligible': true,
  };

  /// Healthcare Provider staff at Hospital Kuala Lumpur.
  static const hospitalEmail = 'hospital@gmail.com';
  static const Map<String, dynamic> _hospitalUser = {
    'id': 'hcp-001',
    'name': 'Dr. Aisyah Karim',
    'email': hospitalEmail,
    'phone': '03-26155555',
    'icNumber': '',
    'bloodGroup': '',
    'dateOfBirth': '',
    'role': 'healthcare',
    'hospitalId': 'hkl',
    'isEligible': false,
  };

  /// Blood Bank Admin at Pusat Darah Negara.
  static const adminEmail = 'admin@gmail.com';
  static const Map<String, dynamic> _adminUser = {
    'id': 'adm-001',
    'name': 'Nurul Aini',
    'email': adminEmail,
    'phone': '03-26175555',
    'icNumber': '',
    'bloodGroup': '',
    'dateOfBirth': '',
    'role': 'admin',
    'isEligible': false,
  };

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    await Future.delayed(_delay);
    final accounts = await _load();
    final account = accounts[email.trim().toLowerCase()];
    if (account == null || account['password'] != password) {
      throw const ApiException('Wrong email or password.', 401);
    }
    return _session(account['user'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> register(Map<String, dynamic> user,
      String password) async {
    await Future.delayed(_delay);
    final accounts = await _load();
    final email = (user['email'] as String).trim().toLowerCase();
    if (accounts.containsKey(email)) {
      throw const ApiException('This email already has an account.', 409);
    }
    final saved = {
      ...user,
      'id': 'fake-${DateTime.now().millisecondsSinceEpoch}',
      'email': email,
      'role': 'donor',
      'isEligible': true,
    };
    accounts[email] = {'password': password, 'user': saved};
    await _storage.write(key: _key, value: jsonEncode(accounts));
    return _session(saved);
  }

  Future<void> forgotPassword() => Future.delayed(_delay);

  Map<String, dynamic> _session(Map<String, dynamic> user) => {
        'token': 'fake-token-${user['id']}',
        'user': user,
      };

  Future<Map<String, Map<String, dynamic>>> _load() async {
    final raw = await _storage.read(key: _key);
    final accounts = <String, Map<String, dynamic>>{};
    if (raw != null) {
      (jsonDecode(raw) as Map<String, dynamic>).forEach(
        (k, v) => accounts[k] = v as Map<String, dynamic>,
      );
    }
    accounts.putIfAbsent(
      demoEmail,
      () => {'password': demoPassword, 'user': _demoUser},
    );
    accounts.putIfAbsent(
      hospitalEmail,
      () => {'password': demoPassword, 'user': _hospitalUser},
    );
    accounts.putIfAbsent(
      adminEmail,
      () => {'password': demoPassword, 'user': _adminUser},
    );
    return accounts;
  }
}
