import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import 'package:blood_connect/data/auth/firebase_staff_creator.dart';
import 'package:blood_connect/features/auth/auth_backend.dart';

void main() {
  late FakeFirebaseFirestore db;
  late MockFirebaseAuth secondary;

  setUp(() {
    db = FakeFirebaseFirestore();
    secondary = MockFirebaseAuth();
  });

  FirebaseStaffCreator make() =>
      FirebaseStaffCreator(secondaryAuth: secondary, firestore: db);

  test('writes a healthcare profile with the hospital id', () async {
    await make().createHospitalStaff(
        name: ' Sunway Medical ',
        email: ' Staff@Sunway.com ',
        hospitalId: 'hosp-9');
    final docs = await db.collection('users').get();
    expect(docs.docs.length, 1);
    final d = docs.docs.single.data();
    expect(d['role'], 'healthcare');
    expect(d['hospitalId'], 'hosp-9');
    expect(d['email'], 'staff@sunway.com');
    expect(d['name'], 'Sunway Medical');
    expect(d['isActive'], true);
    // The helper app is left signed out.
    expect(secondary.currentUser, isNull);
  });

  test('an email that already has a login gives a readable message', () async {
    whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
        .on(secondary)
        .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
    await expectLater(
      make().createHospitalStaff(
          name: 'X', email: 'a@b.com', hospitalId: 'hosp-1'),
      throwsA(isA<AuthFailure>().having((e) => e.message, 'message',
          'This email already has an account.')),
    );
    expect((await db.collection('users').get()).docs, isEmpty);
  });
}
