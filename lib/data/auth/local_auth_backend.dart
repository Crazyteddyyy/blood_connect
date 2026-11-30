import 'dart:convert';

import '../../features/auth/auth_backend.dart';
import '../../features/auth/user_model.dart';
import '../api/api_client.dart';

/// Pretend accounts kept on this device (see FakeAuthBackend). Used by the
/// tests and for working on screens without a network.
class LocalAuthBackend implements AuthBackend {
  @override
  Future<UserModel?> restore() async {
    final api = ApiClient.instance;
    if (!await api.hasToken()) return null;
    final saved = await api.getUserData();
    if (saved == null) return null;
    try {
      return UserModel.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<UserModel> signIn(
      {required String email, required String password}) async {
    try {
      final response =
          await ApiClient.instance.login(email: email, password: password);
      return await _remember(response);
    } on ApiException catch (e) {
      throw AuthFailure(e.message);
    }
  }

  @override
  Future<UserModel> registerDonor(DonorSignUp d) async {
    try {
      final response = await ApiClient.instance.register(
        name: d.name,
        email: d.email,
        password: d.password,
        phone: d.phone,
        icNumber: d.icNumber,
        bloodGroup: d.bloodGroup,
        dateOfBirth: d.dateOfBirth,
      );
      return await _remember(response);
    } on ApiException catch (e) {
      throw AuthFailure(e.message);
    }
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    try {
      await ApiClient.instance.forgotPassword(email: email);
    } on ApiException catch (e) {
      throw AuthFailure(e.message);
    }
  }

  @override
  Future<void> saveProfile({
    required String userId,
    required String name,
    required String phone,
    bool photoChanged = false,
    String? photo,
  }) async {} // pretend accounts: the in-memory user is the record

  @override
  Future<void> savePreferences({
    required String userId,
    required bool alertsOn,
    required bool remindersOn,
  }) async {} // pretend accounts: the in-memory user is the record

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {} // pretend accounts: nothing to change

  @override
  Future<bool> isEmailVerified() async => true; // pretend accounts

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<void> deleteOwnAccount({required String password}) =>
      ApiClient.instance.logout(); // pretend accounts: just sign out

  @override
  Future<void> signOut() => ApiClient.instance.logout();

  Future<UserModel> _remember(Map<String, dynamic> response) async {
    final user =
        UserModel.fromJson(response['user'] as Map<String, dynamic>);
    await ApiClient.instance.saveToken(response['token'] as String);
    await ApiClient.instance.saveUserData(jsonEncode(user.toJson()));
    return user;
  }
}
