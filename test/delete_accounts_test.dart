import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_exceptions/mock_exceptions.dart';

import 'package:blood_connect/data/admin/firestore_donor_repository.dart';
import 'package:blood_connect/data/admin/firestore_hospital_repository.dart';
import 'package:blood_connect/data/auth/firebase_auth_backend.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/auth/auth_backend.dart';

DonorSignUp _signUp() => const DonorSignUp(
  name: 'Ali',
  email: 'p@mail.com',
  password: 'secret123',
  phone: '012-3456789',
  icNumber: '001231101234',
  bloodGroup: 'O+',
  dateOfBirth: '2000-12-31',
);

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  Future<void> seedDonor(String uid) async {
    await db.collection('users').doc(uid).set({
      'name': 'Person',
      'email': 'p@mail.com',
      'role': 'donor',
      'isActive': true,
    });
    await db.collection('donorDirectory').doc(uid).set({'name': 'Person'});
    await db.collection('campaignJoins').doc('c1_${uid}_joined').set({
      'campaignId': 'c1',
      'donorId': uid,
      'kind': 'joined',
    });
    await db.collection('campaignJoins').doc('c1_other_joined').set({
      'campaignId': 'c1',
      'donorId': 'other',
      'kind': 'joined',
    });
  }

  group('a donor deletes their own account', () {
    test('profile, public record and joins go; others stay', () async {
      await seedDonor('u1');
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'u1', email: 'p@mail.com'),
        signedIn: true,
      );
      await FirebaseAuthBackend(
        auth: auth,
        firestore: db,
      ).deleteOwnAccount(password: 'secret123');

      expect((await db.collection('users').doc('u1').get()).exists, false);
      expect(
        (await db.collection('donorDirectory').doc('u1').get()).exists,
        false,
      );
      final joins = await db.collection('campaignJoins').get();
      expect(joins.docs.single['donorId'], 'other');
    });

    test('a wrong password deletes nothing', () async {
      await seedDonor('u1');
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'u1', email: 'p@mail.com'),
        signedIn: true,
      );
      whenCalling(Invocation.method(#reauthenticateWithCredential, null))
          .on(auth.currentUser!)
          .thenThrow(FirebaseAuthException(code: 'invalid-credential'));
      await expectLater(
        FirebaseAuthBackend(
          auth: auth,
          firestore: db,
        ).deleteOwnAccount(password: 'nope'),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.message,
            'message',
            'Your password is wrong.',
          ),
        ),
      );
      expect((await db.collection('users').doc('u1').get()).exists, true);
    });
  });

  group('same email after an admin deleted the profile', () {
    test('sign-up works again on the old login', () async {
      final auth = MockFirebaseAuth();
      whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
          .on(auth)
          .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
      final user = await FirebaseAuthBackend(
        auth: auth,
        firestore: db,
      ).registerDonor(_signUp());
      expect(user.role, 'donor');
      final doc = await db.collection('users').doc(user.id).get();
      expect(doc.exists, true);
    });

    test('an email with a live profile is still refused', () async {
      final auth = MockFirebaseAuth(
        mockUser: MockUser(uid: 'u1', email: 'p@mail.com'),
      );
      await seedDonor('u1');
      whenCalling(Invocation.method(#createUserWithEmailAndPassword, null))
          .on(auth)
          .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
      await expectLater(
        FirebaseAuthBackend(auth: auth, firestore: db).registerDonor(_signUp()),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.message,
            'message',
            contains('already has an account'),
          ),
        ),
      );
    });
  });

  group('an admin deletes', () {
    test('a donor: profile, public record and joins', () async {
      await seedDonor('u1');
      await FirestoreDonorRepository(firestore: db).remove('u1');
      expect((await db.collection('users').doc('u1').get()).exists, false);
      expect(
        (await db.collection('donorDirectory').doc('u1').get()).exists,
        false,
      );
      expect((await db.collection('campaignJoins').get()).docs.length, 1);
    });

    test('a hospital and only its own staff', () async {
      final repo = FirestoreHospitalRepository(firestore: db);
      await repo.add(
        const HospitalAccount(
          id: 'h1',
          name: 'A',
          email: 'a@x',
          isActive: false,
        ),
      );
      await db.collection('users').doc('s1').set({
        'role': 'healthcare',
        'hospitalId': 'h1',
      });
      await db.collection('users').doc('s2').set({
        'role': 'healthcare',
        'hospitalId': 'h2',
      });
      await repo.remove('h1');
      expect((await db.collection('hospitals').doc('h1').get()).exists, false);
      expect((await db.collection('users').doc('s1').get()).exists, false);
      expect((await db.collection('users').doc('s2').get()).exists, true);
    });
  });
}
