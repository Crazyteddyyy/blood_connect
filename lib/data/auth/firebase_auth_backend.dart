import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../features/auth/auth_backend.dart';
import '../../features/auth/user_model.dart';
import '../hospital/donor_directory_entry.dart';

/// Real accounts: Firebase Authentication checks the password, and the
/// Firestore document `users/{uid}` says who the person is and what role
/// they have.
///
/// Who may read or write those documents is decided by `firestore.rules`.
/// This class only follows the same rules; it is not what protects the data.
class FirebaseAuthBackend implements AuthBackend {
  FirebaseAuthBackend({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static const usersCollection = 'users';

  /// The only roles that exist. Anything else gets no access.
  static const roles = {'donor', 'healthcare', 'admin'};

  /// Every field of a donor's profile when they sign up. The Firestore rules
  /// allow exactly these (a test keeps the two lists in step).
  static const donorFields = [
    'name',
    'email',
    'phone',
    'icNumber',
    'bloodGroup',
    'dateOfBirth',
    'role',
    'isActive',
    'createdAt',
  ];

  @override
  Future<UserModel?> restore() async {
    try {
      // On the web the saved sign-in arrives a moment after start-up.
      final fb =
          _auth.currentUser ??
          await _auth.authStateChanges().first.timeout(
            const Duration(seconds: 5),
            onTimeout: () => null,
          );
      if (fb == null) return null;
      return await _profileOf(fb);
    } on AuthFailure {
      // Signed in, but not allowed in (disabled, or no profile).
      await signOut();
      return null;
    } on FirebaseException {
      return null; // No network at start-up: ask to log in again.
    }
  }

  @override
  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fb = cred.user;
      if (fb == null) {
        throw const AuthFailure('Login failed. Please try again.');
      }
      try {
        return await _profileOf(fb);
      } on AuthFailure {
        await _auth.signOut(); // never leave a half-allowed sign-in behind
        rethrow;
      }
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageFor(e));
    } on FirebaseException catch (e) {
      throw AuthFailure(_dataMessageFor(e));
    }
  }

  @override
  Future<UserModel> registerDonor(DonorSignUp d) async {
    final email = d.email.trim().toLowerCase();
    User fb;
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: d.password,
      );
      fb = cred.user!;
    } on FirebaseAuthException catch (e) {
      if (e.code != 'email-already-in-use') throw AuthFailure(messageFor(e));
      fb = await _reuseDeletedAccount(email, d.password);
    }

    // The role is always "donor". The rules refuse anything else, so
    // nobody can make themselves staff or admin from the sign-up form.
    try {
      // The profile and the small public record go in together, or not at all.
      final profile = <String, dynamic>{
        'name': d.name.trim(),
        'email': email,
        'phone': d.phone.trim(),
        'icNumber': d.icNumber.trim(),
        'bloodGroup': d.bloodGroup,
        'dateOfBirth': d.dateOfBirth,
        'role': 'donor',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
      };
      await (_db.batch()
            ..set(_db.collection(usersCollection).doc(fb.uid), profile)
            ..set(
              _db.collection(DonorDirectoryEntry.collection).doc(fb.uid),
              DonorDirectoryEntry.forSignUp(profile),
            ))
          .commit();
    } catch (_) {
      // Do not leave a login with no profile: the email would be stuck.
      try {
        await fb.delete();
      } catch (_) {
        await _auth.signOut();
      }
      throw const AuthFailure(
        'Could not finish creating your account. Please try again.',
      );
    }

    // Ask them to prove the address. Best effort: signing up must not fail
    // because an email could not be sent.
    try {
      await fb.sendEmailVerification();
    } catch (_) {}

    return UserModel(
      id: fb.uid,
      name: d.name.trim(),
      email: email,
      phone: d.phone.trim(),
      icNumber: d.icNumber.trim(),
      bloodGroup: d.bloodGroup,
      dateOfBirth: d.dateOfBirth,
      role: 'donor',
    );
  }

  /// An admin who deletes a donor removes the profile, but the free plan
  /// cannot remove the login. So the email is still "in use". If the person
  /// proves it is theirs (the password works) and no profile is left, they
  /// may sign up again on the same login.
  Future<User> _reuseDeletedAccount(String email, String password) async {
    const taken =
        'This email already has an account. Please log in, '
        'or use Forgot password.';
    final User fb;
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      fb = cred.user!;
    } on FirebaseAuthException {
      throw const AuthFailure(taken);
    }
    try {
      final doc = await _db.collection(usersCollection).doc(fb.uid).get();
      if (!doc.exists) return fb;
    } on FirebaseException {
      // fall through: treat as a live account
    }
    await _auth.signOut();
    throw const AuthFailure(taken);
  }

  @override
  Future<void> deleteOwnAccount({required String password}) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const AuthFailure('You are not logged in. Please log in again.');
    }
    try {
      // Prove it is them first.
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(
        e.code == 'invalid-credential' ||
                e.code == 'wrong-password' ||
                e.code == 'invalid-login-credentials'
            ? 'Your password is wrong.'
            : messageFor(e),
      );
    }
    try {
      // Profile, public record and campaign joins go together, or not at all.
      final joins = await _db
          .collection('campaignJoins')
          .where('donorId', isEqualTo: user.uid)
          .get();
      final batch = _db.batch()
        ..delete(_db.collection(usersCollection).doc(user.uid))
        ..delete(
          _db.collection(DonorDirectoryEntry.collection).doc(user.uid),
        );
      for (final j in joins.docs) {
        batch.delete(j.reference);
      }
      await batch.commit();
    } on FirebaseException catch (e) {
      throw AuthFailure(_dataMessageFor(e));
    }
    // The data is gone. Now remove the login too. If that fails, sign out:
    // the same email can sign up again.
    try {
      await user.delete();
    } catch (_) {
      await _auth.signOut();
    }
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Same answer whether or not the email has an account, so nobody can
      // use this screen to find out who is registered.
      if (e.code == 'user-not-found') return;
      throw AuthFailure(messageFor(e));
    }
  }

  @override
  Future<void> saveProfile({
    required String userId,
    required String name,
    required String phone,
    bool photoChanged = false,
    String? photo,
  }) async {
    // Only these fields: the rules refuse anything else. The photo lives in
    // the profile itself (the free plan has no file storage).
    try {
      await _db.collection(usersCollection).doc(userId).update({
        'name': name,
        'phone': phone,
        if (photoChanged) 'photoUrl': photo ?? FieldValue.delete(),
      });
      await _syncDirectoryName(userId, name);
    } on FirebaseException catch (e) {
      throw AuthFailure(_dataMessageFor(e));
    }
  }

  @override
  Future<void> savePreferences({
    required String userId,
    required bool alertsOn,
    required bool remindersOn,
  }) async {
    try {
      await _db.collection(usersCollection).doc(userId).update({
        'alertsOn': alertsOn,
        'remindersOn': remindersOn,
      });
    } on FirebaseException catch (e) {
      throw AuthFailure(_dataMessageFor(e));
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const AuthFailure('You are not logged in. Please log in again.');
    }
    try {
      // Prove it is them first, then change it.
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: currentPassword),
      );
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(
        e.code == 'requires-recent-login'
            ? 'Please log in again, then change your password.'
            : e.code == 'invalid-credential' ||
                  e.code == 'wrong-password' ||
                  e.code == 'invalid-login-credentials'
            ? 'Your current password is wrong.'
            : messageFor(e),
      );
    }
  }

  @override
  Future<bool> isEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageFor(e));
    }
    return _auth.currentUser?.emailVerified ?? false;
  }

  @override
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('You are not logged in. Please log in again.');
    }
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(messageFor(e));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  /// Keeps the hospitals' short name in step. Best effort: an old donor may
  /// have no public record yet, and that must not fail the save.
  Future<void> _syncDirectoryName(String uid, String name) async {
    try {
      await _db.collection(DonorDirectoryEntry.collection).doc(uid).update({
        'name': DonorDirectoryEntry.shortName(name),
      });
    } catch (_) {}
  }

  /// A donor who signed up before hospitals could search donors has no public
  /// record. Make it at their next login. Best effort.
  Future<void> _ensureDirectory(String uid, Map<String, dynamic> user) async {
    try {
      final ref = _db.collection(DonorDirectoryEntry.collection).doc(uid);
      if (!(await ref.get()).exists) {
        await ref.set(DonorDirectoryEntry.forSignUp(user));
      }
    } catch (_) {}
  }

  // ── Helpers ─────────────────────────────────────────────────────────────

  /// Reads `users/{uid}` and checks the person may come in.
  Future<UserModel> _profileOf(User fb) async {
    final DocumentSnapshot<Map<String, dynamic>> doc;
    try {
      doc = await _db.collection(usersCollection).doc(fb.uid).get();
    } on FirebaseException catch (e) {
      throw AuthFailure(_dataMessageFor(e));
    }
    final data = doc.data();
    if (!doc.exists || data == null) {
      throw const AuthFailure(
        'This account was deleted or has no profile yet. Donors can sign up '
        'again with the same email. Staff, please ask the blood bank admin.',
      );
    }
    if (data['isActive'] == false) {
      throw const AuthFailure(
        'This account has been disabled. Please contact the blood bank.',
      );
    }
    final role = data['role'];
    if (role is! String || !roles.contains(role)) {
      throw const AuthFailure('This account has no access.');
    }
    if (role == 'donor') await _ensureDirectory(fb.uid, data);
    return UserModel.fromJson({
      ...data,
      'id': fb.uid,
      'email': fb.email ?? data['email'],
      'role': role,
      // Only a saved photo counts. Anything else (an old phone file path)
      // would not open on another device.
      'photoUrl': _savedPhoto(data['photoUrl']),
    });
  }

  /// Plain words for a Firebase sign-in or sign-up error code.
  static String? _savedPhoto(Object? v) =>
      v is String && v.startsWith('data:image/') ? v : null;

  static String messageFor(FirebaseAuthException e) => switch (e.code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' ||
    'invalid-login-credentials' => 'Wrong email or password.',
    'invalid-email' => 'Enter a valid email address.',
    'user-disabled' =>
      'This account has been disabled. Please contact the blood bank.',
    'too-many-requests' =>
      'Too many tries. Please wait a few minutes and try again.',
    'network-request-failed' =>
      'No internet connection. Please check it and try again.',
    'email-already-in-use' => 'This email already has an account.',
    'weak-password' => 'Choose a stronger password.',
    'operation-not-allowed' =>
      'Email login is not turned on for this project yet.',
    _ => 'Something went wrong (${e.code}). Please try again.',
  };

  static String _dataMessageFor(FirebaseException e) => switch (e.code) {
    'permission-denied' =>
      'This account cannot sign in here. '
          'Please contact the blood bank.',
    'unavailable' || 'deadline-exceeded' =>
      'No internet connection. Please check it and try again.',
    _ => 'Something went wrong (${e.code}). Please try again.',
  };
}
