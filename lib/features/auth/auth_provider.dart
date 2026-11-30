import 'package:flutter/foundation.dart';

import '../../data/auth/local_auth_backend.dart';
import 'auth_backend.dart';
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
    AppSurface.phone =>
      'This account is for staff. '
          'Please use the Blood Connect website.',
    AppSurface.web =>
      'This website is for hospital staff and blood '
          'bank admins. Donors, please use the Blood Connect phone app.',
  };
}

class AuthProvider extends ChangeNotifier {
  AuthProvider({this.surface = AppSurface.phone, AuthBackend? backend})
    : _backend = backend ?? LocalAuthBackend();

  final AppSurface surface;
  final AuthBackend _backend;

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _user;
  String? _errorMessage;
  bool _isLoading = false;

  AuthStatus get status => _status;
  UserModel? get user => _user;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _status == AuthStatus.authenticated;

  /// True when logins are pretend accounts on this device, not Firebase.
  /// Only then are the test-login shortcuts shown.
  bool get isOffline => _backend is LocalAuthBackend;

  /// Called at app start: restores the last sign-in, if any.
  Future<void> checkAuth() async {
    try {
      final saved = await _backend.restore();
      if (saved != null && surface.allows(saved)) {
        _user = saved;
        _status = AuthStatus.authenticated;
      } else {
        // Nobody saved, or a session from the other app's role.
        if (saved != null) await _backend.signOut();
        _status = AuthStatus.unauthenticated;
      }
    } catch (_) {
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    _setLoading(true);
    _clearError();
    try {
      final user = await _backend.signIn(email: email, password: password);
      // Right password, wrong app: don't sign in here.
      if (!surface.allows(user)) {
        await _backend.signOut();
        _setError(surface.wrongAppMessage);
        return false;
      }
      _user = user;
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on AuthFailure catch (e) {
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
      _user = await _backend.registerDonor(
        DonorSignUp(
          name: name,
          email: email,
          password: password,
          phone: phone,
          icNumber: icNumber,
          bloodGroup: bloodGroup,
          dateOfBirth: dateOfBirth,
        ),
      );
      _status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on AuthFailure catch (e) {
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
      await _backend.sendPasswordReset(email: email);
      return true;
    } on AuthFailure catch (e) {
      _setError(e.message);
      return false;
    } catch (_) {
      _setError('Could not send reset email. Please try again.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Offline only: loads a pretend donor so screens can be tried without a
  /// backend. The login pages show its button only when [isOffline].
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
  /// Name and phone are saved online. The photo stays on this phone for now.
  /// TODO(firebase): upload the photo (needs Firebase Storage).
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
      final newPhoto = removePhoto ? null : (photoUrl ?? _user!.photoUrl);
      await _backend.saveProfile(
        userId: _user!.id,
        name: name.trim(),
        phone: phone.trim(),
        photoChanged: newPhoto != _user!.photoUrl,
        photo: newPhoto,
      );
      _user = _user!.copyWith(
        name: name.trim(),
        phone: phone.trim(),
        photoUrl: photoUrl,
        removePhoto: removePhoto,
      );
      return true;
    } on AuthFailure catch (e) {
      _setError(e.message);
      return false;
    } catch (_) {
      _setError('Could not save your profile. Please try again.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Turns the Profile switches on or off. The screen changes at once and is
  /// put back if saving fails. False (with [errorMessage]) then.
  Future<bool> setPreferences({bool? alertsOn, bool? remindersOn}) async {
    final before = _user;
    if (before == null) return false;
    final next = before.copyWith(alertsOn: alertsOn, remindersOn: remindersOn);
    if (next.alertsOn == before.alertsOn &&
        next.remindersOn == before.remindersOn) {
      return true;
    }
    _clearError();
    _user = next;
    notifyListeners();
    try {
      await _backend.savePreferences(
        userId: before.id,
        alertsOn: next.alertsOn,
        remindersOn: next.remindersOn,
      );
      return true;
    } on AuthFailure catch (e) {
      _user = before;
      _setError(e.message);
      return false;
    } catch (_) {
      _user = before;
      _setError('Could not save the setting. Please try again.');
      return false;
    }
  }

  /// Changes the logged-in person's password. False (with [errorMessage]) if
  /// the current password is wrong or Firebase refuses the new one.
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _setLoading(true);
    _clearError();
    try {
      await _backend.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return true;
    } on AuthFailure catch (e) {
      _setError(e.message);
      return false;
    } catch (_) {
      _setError('Could not change the password. Please try again.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Null until checked; false shows the "verify your email" row.
  bool? _emailVerified;
  bool? get emailVerified => _emailVerified;

  /// Asks the server whether the email is verified now. Quiet on failure.
  Future<void> refreshEmailVerified() async {
    try {
      _emailVerified = await _backend.isEmailVerified();
    } catch (_) {
      return; // keep what we knew; no network is not a reason to nag
    }
    notifyListeners();
  }

  /// Sends the link. False (with [errorMessage]) if it could not be sent.
  Future<bool> sendVerificationEmail() async {
    _clearError();
    try {
      await _backend.sendEmailVerification();
      return true;
    } on AuthFailure catch (e) {
      _setError(e.message);
      return false;
    } catch (_) {
      _setError('Could not send the email. Please try again.');
      return false;
    }
  }

  /// Deletes the logged-in donor's account for good. False (with
  /// [errorMessage]) if the password is wrong or it could not be done.
  Future<bool> deleteAccount({required String password}) async {
    _setLoading(true);
    _clearError();
    try {
      await _backend.deleteOwnAccount(password: password);
      _emailVerified = null;
      _user = null;
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return true;
    } on AuthFailure catch (e) {
      _setError(e.message);
      return false;
    } catch (_) {
      _setError('Could not delete the account. Please try again.');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    _emailVerified = null;
    try {
      await _backend.signOut();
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
