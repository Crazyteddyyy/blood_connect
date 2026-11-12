import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../data/api/api_client.dart';
import 'user_model.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// Which Blood Connect app is running.
/// The phone app is for donors. The website is for staff: hospital
/// staff and blood bank admins, each with their own pages.
enum AppSurface { phone, web }

extension AppSurfaceRoles on AppSurface {
  bool allows(UserModel user) => switch (this) {
        AppSurface.phone => user.isDonor,
        AppSurface.web => user.isHealthcare || user.isAdmin,
      };

  String get wrongAppMessage => switch (this) {
        AppSurface.phone => 'This account is for staff. '
            'Please use the Blood Connect website.',
        AppSurface.web => 'This website is for hospital staff and blood '
            'bank admins. Donors, please use the Blood Connect phone app.',
      };
}

class AuthProvider extends ChangeNotifier {
  AuthProvider({this.surface = AppSurface.phone});

  final AppSurface surface;

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _user;
  String? _errorMessage;
  bool _isLoading = false;

  AuthStatus get status => _status;
  UserModel? get user => _user;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _status == AuthStatus.authenticated;

  /// Called at app start — checks for a stored token.
  Future<void> checkAuth() async {
    final hasToken = await ApiClient.instance.hasToken();
    if (hasToken) {
      final userJson = await ApiClient.instance.getUserData();
      if (userJson != null) {
        try {
          final saved = UserModel.fromJson(
            jsonDecode(userJson) as Map<String, dynamic>,
          );
          if (surface.allows(saved)) {
            _user = saved;
            _status = AuthStatus.authenticated;
          } else {
            // A saved session from the other app's role: start fresh.
            await ApiClient.instance.logout();
            _status = AuthStatus.unauthenticated;
          }
        } catch (_) {
          _status = AuthStatus.unauthenticated;
        }
      } else {
        _status = AuthStatus.unauthenticated;
      }
    } else {
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _clearError();
    try {
      final response = await ApiClient.instance.login(
        email: email,
        password: password,
      );
      final token = response['token'] as String;
      final userJson = response['user'] as Map<String, dynamic>;
      final user = UserModel.fromJson(userJson);
      // Right password, wrong app: don't sign in here.
      if (!surface.allows(user)) {
        _setError(surface.wrongAppMessage);
        return false;
      }
      _user = user;
      await ApiClient.instance.saveToken(token);
      await ApiClient.instance.saveUserData(jsonEncode(_user!.toJson()));
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _setError(e.message);
      return false;
    } catch (_) {
      _setError('Login failed. Please try again.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String icNumber,
    required String bloodGroup,
    required String dateOfBirth,
  }) async {
    _setLoading(true);
    _clearError();
    try {
      final response = await ApiClient.instance.register(
        name: name,
        email: email,
        password: password,
        phone: phone,
        icNumber: icNumber,
        bloodGroup: bloodGroup,
        dateOfBirth: dateOfBirth,
      );
      final token = response['token'] as String;
      final userJson = response['user'] as Map<String, dynamic>;
      _user = UserModel.fromJson(userJson);
      await ApiClient.instance.saveToken(token);
      await ApiClient.instance.saveUserData(jsonEncode(_user!.toJson()));
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _setError(e.message);
      return false;
    } catch (_) {
      _setError('Registration failed. Please try again.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> forgotPassword({required String email}) async {
    _setLoading(true);
    _clearError();
    try {
      await ApiClient.instance.forgotPassword(email: email);
      return true;
    } on ApiException catch (e) {
      _setError(e.message);
      return false;
    } catch (_) {
      _setError('Could not send reset email. Please try again.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Dev-only: loads a hardcoded donor so the UI can be tested without a backend.
  Future<void> loginWithMockUser() async {
    _user = const UserModel(
      id: 'dev-001',
      name: 'Jayson Wong',
      email: 'jayson@example.com',
      phone: '011-12345678',
      icNumber: '001231101234',
      bloodGroup: 'O+',
      dateOfBirth: '2000-12-31',
      role: 'donor',
      isEligible: true,
    );
    _status = AuthStatus.authenticated;
    notifyListeners();
  }

  /// Updates the fields a donor may change themselves.
  /// [photoUrl] sets a new profile picture; [removePhoto] clears it.
  /// Mock for now: changes the in-memory user only.
  /// TODO(backend): upload the photo, PUT /users/me, then save the
  /// returned user (with the server's photo address).
  Future<bool> updateProfile({
    required String name,
    required String phone,
    String? photoUrl,
    bool removePhoto = false,
  }) async {
    if (_user == null) return false;
    _setLoading(true);
    _clearError();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      _user = _user!.copyWith(
        name: name.trim(),
        phone: phone.trim(),
        photoUrl: photoUrl,
        removePhoto: removePhoto,
      );
      return true;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    try {
      await ApiClient.instance.logout();
    } catch (e) {
      // Still sign out locally if clearing storage fails.
      debugPrint('logout: could not clear storage: $e');
    }
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }
}
