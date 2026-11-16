import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/admin/firestore_donor_repository.dart';
import 'package:blood_connect/data/auth/firebase_auth_backend.dart';
import 'package:blood_connect/data/hospital/donor_directory_entry.dart';
import 'package:blood_connect/data/hospital/firestore_donor_directory.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/auth/auth_backend.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

const _signUp = DonorSignUp(
  name: 'Jayson Wong',
  email: 'j@x.com',
  password: 'secret123',
  phone: '012-3456789',
  icNumber: '001231101234',
  bloodGroup: 'O+',
  dateOfBirth: '2000-12-31',
);

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  test('short names keep hospitals from seeing full names', () {
    expect(DonorDirectoryEntry.shortName('Jayson Wong'), 'Jayson W.');
    expect(DonorDirectoryEntry.shortName('Ali bin Abu Bakar'), 'Ali B.');
    expect(DonorDirectoryEntry.shortName('Mei'), 'Mei');
    expect(DonorDirectoryEntry.shortName('  '), '');
  });

  test('sign-up makes the public record with no IC and no phone', () async {
    final backend = FirebaseAuthBackend(
      auth: MockFirebaseAuth(),
      firestore: db,
    );
    final user = await backend.registerDonor(_signUp);
    final doc = await db
        .collection(DonorDirectoryEntry.collection)
        .doc(user.id)
        .get();
    expect(doc.data(), {
      'name': 'Jayson W.',
      'bloodGroup': 'O+',
      'isActive': true,
    });
  });

  test('an older donor gets a public record at their next login', () async {
    await db.collection('users').doc('u1').set({
      'name': 'Mei Ling Tan',
      'email': 'p@mail.com',
      'phone': '011',
      'icNumber': '9',
      'bloodGroup': 'A-',
      'dateOfBirth': '2000-01-01',
      'role': 'donor',
      'isActive': true,
    });
    final auth = MockFirebaseAuth(
      mockUser: MockUser(uid: 'u1', email: 'p@mail.com'),
    );
    await FirebaseAuthBackend(
      auth: auth,
      firestore: db,
    ).signIn(email: 'p@mail.com', password: 'x');
    final doc = await db.collection('donorDirectory').doc('u1').get();
    expect(doc['name'], 'Mei T.');
    expect(doc['bloodGroup'], 'A-');
  });

  test('changing the name changes the short name too', () async {
    final backend = FirebaseAuthBackend(
      auth: MockFirebaseAuth(),
      firestore: db,
    );
    final user = await backend.registerDonor(_signUp);
    await backend.saveProfile(userId: user.id, name: 'Jay Lim', phone: '019-1');
    expect(
      (await db.collection('donorDirectory').doc(user.id).get())['name'],
      'Jay L.',
    );
  });

  test('admin disable and donation keep the public record in step', () async {
    final backend = FirebaseAuthBackend(
      auth: MockFirebaseAuth(),
      firestore: db,
    );
    final user = await backend.registerDonor(_signUp);
    final repo = FirestoreDonorRepository(firestore: db);

    await repo.recordDonation(
      user.id,
      count: 1,
      at: DateTime(2026, 11, 1),
      type: DonationType.plasma,
    );
    var doc = (await db.collection('donorDirectory').doc(user.id).get())
        .data()!;
    expect(doc['lastDonation'], isA<Timestamp>());
    expect(doc['lastDonationType'], 'plasma');
    expect(doc.containsKey('phone'), false);
    expect(doc.containsKey('icNumber'), false);

    await repo.setActive(user.id, false);
    doc = (await db.collection('donorDirectory').doc(user.id).get()).data()!;
    expect(doc['isActive'], false);
  });

  test('hospital provider lists real donors and leaves distance out', () async {
    final backend = FirebaseAuthBackend(
      auth: MockFirebaseAuth(),
      firestore: db,
    );
    final ali = await backend.registerDonor(_signUp);
    await FirestoreDonorRepository(firestore: db).setActive(ali.id, true);
    await db.collection('donorDirectory').doc('off').set({
      'name': 'Off D.',
      'bloodGroup': 'O+',
      'isActive': false,
    });

    final p = HospitalProvider(
      donorDirectory: FirestoreDonorDirectory(firestore: db),
    )..connect();
    expect(p.matchingDonors('O+'), isEmpty);
    await _settle();
    final found = p.matchingDonors('O+');
    expect(found.map((d) => d.name), ['Jayson W.']);
    expect(p.hasDistances, false);
    // O+ blood cannot go to an O- patient.
    expect(p.matchingDonors('O-'), isEmpty);
    p.dispose();
  });
}
