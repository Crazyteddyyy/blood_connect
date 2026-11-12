import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import 'package:blood_connect/data/auth/firebase_auth_backend.dart';
import 'package:blood_connect/features/auth/auth_backend.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';

DonorSignUp _signUp() => const DonorSignUp(
  name: ' Ali ',
  email: 'Ali@Mail.com',
  password: 'secret123',
  phone: '012-3456789',
  icNumber: '001231101234',
  bloodGroup: 'O+',
  dateOfBirth: '2000-12-31',
);

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  FirebaseAuthBackend backendFor(MockFirebaseAuth auth) =>
      FirebaseAuthBackend(auth: auth, firestore: db);

  Future<void> addProfile(String uid, Map<String, dynamic> extra) =>
      db.collection('users').doc(uid).set({
        'name': 'Person',
        'email': 'p@mail.com',
        'phone': '011',
        'icNumber': '',
        'bloodGroup': '',
        'dateOfBirth': '',
        'isActive': true,
        ...extra,
      });

  MockFirebaseAuth authWith(String uid) => MockFirebaseAuth(
    mockUser: MockUser(uid: uid, email: 'p@mail.com'),
  );

  test('sign-up writes role donor and exactly the allowed fields', () async {
    final auth = MockFirebaseAuth();
    final user = await backendFor(auth).registerDonor(_signUp());
    expect(user.role, 'donor');
    expect(user.name, 'Ali');
    expect(user.email, 'ali@mail.com');
    final doc = await db.collection('users').doc(user.id).get();
    expect(doc.data()!.keys.toSet(), FirebaseAuthBackend.donorFields.toSet());
    expect(doc['role'], 'donor');
    expect(doc['isActive'], true);
  });

  test('sign-in returns the profile role', () async {
    await addProfile('u1', {'role': 'healthcare', 'hospitalId': 'hkl'});
    final user = await backendFor(authWith('u1'))
        .signIn(email: 'p@mail.com', password: 'x');
    expect(user.role, 'healthcare');
    expect(user.id, 'u1');
  });

  test('wrong password gives a readable message', () async {
    final auth = MockFirebaseAuth();
    whenCalling(Invocation.method(#signInWithEmailAndPassword, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'invalid-credential'));
    expect(
      () => backendFor(auth).signIn(email: 'a@b.com', password: 'x'),
      throwsA(
        isA<AuthFailure>().having(
          (e) => e.message,
          'message',
          'Wrong email or password.',
        ),
      ),
    );
  });

  test('disabled account is refused and signed out', () async {
    await addProfile('u2', {'role': 'admin', 'isActive': false});
    final auth = authWith('u2');
    await expectLater(
      backendFor(auth).signIn(email: 'p@mail.com', password: 'x'),
      throwsA(isA<AuthFailure>()),
    );
    expect(auth.currentUser, isNull);
  });

  test('account with no profile is refused and signed out', () async {
    final auth = authWith('ghost');
    await expectLater(
      backendFor(auth).signIn(email: 'p@mail.com', password: 'x'),
      throwsA(isA<AuthFailure>()),
    );
    expect(auth.currentUser, isNull);
  });

  test('unknown role is refused', () async {
    await addProfile('u3', {'role': 'superuser'});
    await expectLater(
      backendFor(authWith('u3')).signIn(email: 'p@mail.com', password: 'x'),
      throwsA(isA<AuthFailure>()),
    );
  });

  test('restore returns the signed-in person, or null', () async {
    await addProfile('u4', {'role': 'donor'});
    final signedIn = authWith('u4');
    await signedIn.signInWithEmailAndPassword(
      email: 'p@mail.com',
      password: 'x',
    );
    expect((await backendFor(signedIn).restore())?.id, 'u4');
    expect(await backendFor(MockFirebaseAuth()).restore(), isNull);
  });

  test('password reset gives the same answer for unknown email', () async {
    final auth = MockFirebaseAuth();
    whenCalling(Invocation.method(#sendPasswordResetEmail, null))
        .on(auth)
        .thenThrow(FirebaseAuthException(code: 'user-not-found'));
    await backendFor(auth).sendPasswordReset(email: 'no@one.com');
  });

  test('provider signs out when the role is wrong for the app', () async {
    await addProfile('u5', {'role': 'admin'});
    final auth = authWith('u5');
    final provider = AuthProvider(backend: backendFor(auth)); // phone
    final ok = await provider.login(email: 'p@mail.com', password: 'x');
    expect(ok, false);
    expect(provider.errorMessage, AppSurface.phone.wrongAppMessage);
    expect(auth.currentUser, isNull);
  });

  test('provider lets staff into the website', () async {
    await addProfile('u6', {'role': 'healthcare'});
    final provider = AuthProvider(
      surface: AppSurface.web,
      backend: backendFor(authWith('u6')),
    );
    expect(await provider.login(email: 'p@mail.com', password: 'x'), true);
    expect(provider.user!.isHealthcare, true);
  });

  test('saveProfile changes only name and phone', () async {
    await addProfile('u7', {'role': 'donor'});
    await backendFor(authWith('u7'))
        .saveProfile(userId: 'u7', name: 'New Name', phone: '019-999');
    final d = (await db.collection('users').doc('u7').get()).data()!;
    expect(d['name'], 'New Name');
    expect(d['phone'], '019-999');
    expect(d['role'], 'donor');
    expect(d['email'], 'p@mail.com');
  });

  test('saveProfile on a missing profile gives a readable failure', () async {
    await expectLater(
      backendFor(authWith('nobody'))
          .saveProfile(userId: 'nobody', name: 'A', phone: '1'),
      throwsA(isA<AuthFailure>()),
    );
  });

  test('provider keeps the old name when saving fails', () async {
    await addProfile('u8', {'role': 'donor', 'name': 'Old'});
    final provider = AuthProvider(backend: backendFor(authWith('u8')));
    await provider.login(email: 'p@mail.com', password: 'x');
    await db.collection('users').doc('u8').delete();
    final ok = await provider.updateProfile(name: 'New', phone: '1');
    expect(ok, false);
    expect(provider.user!.name, 'Old');
    expect(provider.errorMessage, isNotNull);
  });
}
