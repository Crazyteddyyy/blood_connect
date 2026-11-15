import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../features/admin/staff_account_creator.dart';
import '../../features/auth/auth_backend.dart';
import 'firebase_auth_backend.dart';

/// Makes hospital staff logins from the admin's website.
///
/// Creating a login with the normal Firebase app would sign the admin out
/// and sign the new person in. So the login is made on a second, separate
/// Firebase app. The profile document is written with the admin's own
/// session, and the rules only allow that for an admin.
///
/// The new person gets a random password nobody sees, plus an email to set
/// their own.
class FirebaseStaffCreator implements StaffAccountCreator {
  FirebaseStaffCreator({
    FirebaseAuth? secondaryAuth,
    FirebaseFirestore? firestore,
  }) : _cachedAuth = secondaryAuth,
       _db = firestore ?? FirebaseFirestore.instance;

  static const _appName = 'staff-creator';

  FirebaseAuth? _cachedAuth;
  final FirebaseFirestore _db;

  Future<FirebaseAuth> _auth() async {
    final existing = _cachedAuth;
    if (existing != null) return existing;
    FirebaseApp app;
    try {
      app = Firebase.app(_appName);
    } on FirebaseException {
      app = await Firebase.initializeApp(
        name: _appName,
        options: Firebase.app().options,
      );
    }
    return _cachedAuth = FirebaseAuth.instanceFor(app: app);
  }

  @override
  Future<void> createHospitalStaff({
    required String name,
    required String email,
    required String hospitalId,
  }) async {
    final auth = await _auth();
    final address = email.trim().toLowerCase();
    final User created;
    try {
      created = (await auth.createUserWithEmailAndPassword(
        email: address,
        password: _randomPassword(),
      )).user!;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(FirebaseAuthBackend.messageFor(e));
    }

    try {
      await _db
          .collection(FirebaseAuthBackend.usersCollection)
          .doc(created.uid)
          .set({
            'name': name.trim(),
            'email': address,
            'phone': '',
            'icNumber': '',
            'bloodGroup': '',
            'dateOfBirth': '',
            'role': 'healthcare',
            'hospitalId': hospitalId,
            'hospitalName': name.trim(),
            'isActive': true,
            'createdAt': FieldValue.serverTimestamp(),
          });
    } catch (_) {
      // No half-made accounts: remove the login so the email is free again.
      try {
        await created.delete();
      } catch (_) {}
      await auth.signOut();
      throw const AuthFailure('Could not save the account. Please try again.');
    }

    try {
      await auth.sendPasswordResetEmail(email: address);
    } on FirebaseAuthException {
      await auth.signOut();
      throw const AuthFailure(
        'The account was made, but the email to set a '
        'password could not be sent. Ask them to use "Forgot password".',
      );
    }
    await auth.signOut();
  }

  static String _randomPassword() {
    const chars =
        'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#%';
    final r = Random.secure();
    return List.generate(24, (_) => chars[r.nextInt(chars.length)]).join();
  }
}
