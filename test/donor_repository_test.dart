import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/admin/firestore_donor_repository.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreDonorRepository repo;

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = FirestoreDonorRepository(firestore: db);
    await db.collection('users').doc('d1').set({
      'name': 'Ali',
      'email': 'ali@x.com',
      'phone': '011-12345678',
      'icNumber': '001231101234',
      'bloodGroup': 'O+',
      'dateOfBirth': '2000-12-31',
      'role': 'donor',
      'isActive': true,
    });
    await db.collection('users').doc('s1').set({
      'name': 'Staff',
      'role': 'healthcare',
      'isActive': true,
    });
  });

  test('watch lists donors only, read from the users documents', () async {
    final list = await repo.watch().first;
    expect(list.single.id, 'd1');
    expect(list.single.name, 'Ali');
    expect(list.single.bloodGroup, 'O+');
    expect(list.single.dateOfBirth, DateTime(2000, 12, 31));
    expect(list.single.donationCount, 0);
    expect(list.single.lastDonation, isNull);
  });

  test('setActive and recordDonation write to the donor document', () async {
    await repo.setActive('d1', false);
    await repo.recordDonation(
      'd1',
      count: 3,
      at: DateTime(2026, 11, 1),
      type: DonationType.platelets,
    );
    final d = (await repo.watch().first).single;
    expect(d.isActive, false);
    expect(d.donationCount, 3);
    expect(d.lastDonation, DateTime(2026, 11, 1));
    expect(d.lastDonationType, DonationType.platelets);
    final raw = (await db.collection('users').doc('d1').get()).data()!;
    expect(raw['lastDonation'], isA<Timestamp>());
  });

  test('admin provider shows real donors and saves a disable', () async {
    final admin = AdminProvider(donorRepository: repo)..connect();
    expect(admin.donors(), isEmpty);
    await _settle();
    expect(admin.donors().single.name, 'Ali');
    expect(admin.donorError, isNull);

    admin.setDonorActive('d1', false, by: 'Admin');
    await _settle();
    expect((await db.collection('users').doc('d1').get())['isActive'], false);
    expect(admin.donorById('d1')!.isActive, false);
    admin.dispose();
  });
}
