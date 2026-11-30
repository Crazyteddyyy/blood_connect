import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/auth/firebase_auth_backend.dart';
import 'package:blood_connect/data/auth/local_auth_backend.dart';
import 'package:blood_connect/features/auth/auth_backend.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/auth/user_model.dart';

class _FailingBackend extends LocalAuthBackend {
  @override
  Future<void> savePreferences({
    required String userId,
    required bool alertsOn,
    required bool remindersOn,
  }) async => throw const AuthFailure('No internet connection.');
}

void main() {
  late FakeFirebaseFirestore db;

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.collection('users').doc('u1').set({
      'name': 'Ali',
      'email': 'p@mail.com',
      'phone': '011',
      'icNumber': '',
      'bloodGroup': 'O+',
      'dateOfBirth': '2000-01-01',
      'role': 'donor',
      'isActive': true,
    });
  });

  FirebaseAuthBackend backend() => FirebaseAuthBackend(
    auth: MockFirebaseAuth(
      mockUser: MockUser(uid: 'u1', email: 'p@mail.com'),
    ),
    firestore: db,
  );

  test('a donor with no saved switches has both on', () async {
    final user = await backend().signIn(email: 'p@mail.com', password: 'x');
    expect(user.alertsOn, isTrue);
    expect(user.remindersOn, isTrue);
  });

  test('the switches are saved in the profile and read back', () async {
    final b = backend();
    final p = AuthProvider(backend: b);
    await p.login(email: 'p@mail.com', password: 'x');
    expect(await p.setPreferences(alertsOn: false), isTrue);
    expect(p.user!.alertsOn, isFalse);
    expect(p.user!.remindersOn, isTrue);

    final doc = (await db.collection('users').doc('u1').get()).data()!;
    expect(doc['alertsOn'], false);
    expect(doc['remindersOn'], true);

    // The next login (another phone, or tomorrow) sees the same.
    final again = await backend().signIn(email: 'p@mail.com', password: 'x');
    expect(again.alertsOn, isFalse);
    expect(again.remindersOn, isTrue);
  });

  test('turning reminders off keeps alerts as they were', () async {
    final p = AuthProvider(backend: backend());
    await p.login(email: 'p@mail.com', password: 'x');
    await p.setPreferences(alertsOn: false);
    await p.setPreferences(remindersOn: false);
    final doc = (await db.collection('users').doc('u1').get()).data()!;
    expect(doc['alertsOn'], false);
    expect(doc['remindersOn'], false);
  });

  test('if saving fails the switch goes back and says why', () async {
    final p = AuthProvider(backend: _FailingBackend());
    await p.loginWithMockUser();
    expect(p.user!.alertsOn, isTrue);
    expect(await p.setPreferences(alertsOn: false), isFalse);
    expect(p.user!.alertsOn, isTrue);
    expect(p.errorMessage, 'No internet connection.');
  });

  test('the model remembers the switches', () {
    const u = UserModel(
      id: 'u',
      name: 'n',
      email: 'e',
      phone: 'p',
      icNumber: 'i',
      bloodGroup: 'O+',
      dateOfBirth: '2000-01-01',
      role: 'donor',
      alertsOn: false,
    );
    final back = UserModel.fromJson(u.toJson());
    expect(back.alertsOn, isFalse);
    expect(back.remindersOn, isTrue);
    expect(u.copyWith(remindersOn: false).alertsOn, isFalse);
  });
}
