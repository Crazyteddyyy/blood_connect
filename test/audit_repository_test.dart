import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/admin/firestore_audit_repository.dart';
import 'package:blood_connect/data/admin/firestore_donor_repository.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreAuditRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreAuditRepository(
      firestore: db,
      auth: MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(uid: 'admin-1'),
      ),
    );
  });

  test('a change is saved with the allowed fields and the admin id', () async {
    final admin = AdminProvider(auditRepository: repo)..connect();
    admin.setStock('A+', 7, by: 'Nurul');
    await _settle();

    final docs = (await db.collection('auditLog').get()).docs;
    expect(
      docs.single.data().keys.toSet(),
      FirestoreAuditRepository.fields.toSet().difference({'donorId'}),
    );
    expect(docs.single['byId'], 'admin-1');
    expect(docs.single['by'], 'Nurul');
    expect(docs.single['message'], 'Stock A+: 24 to 7 units');
    admin.dispose();
  });

  test('a donor change keeps the donor id', () async {
    await db.collection('users').doc('d1').set({
      'name': 'Ali',
      'role': 'donor',
      'bloodGroup': 'O+',
      'isActive': true,
    });
    final admin = AdminProvider(
      auditRepository: repo,
      donorRepository: FirestoreDonorRepository(firestore: db),
    )..connect();
    await _settle();
    admin.setDonorActive('d1', false, by: 'Nurul');
    await _settle();
    final doc = (await db.collection('auditLog').get()).docs.single;
    expect(doc['donorId'], 'd1');
    expect(admin.auditFor('d1').single.message, 'Account disabled');
    admin.dispose();
  });

  test('the list is there again after a restart, oldest first', () async {
    final first = AdminProvider(auditRepository: repo)..connect();
    first.setStock('A+', 1, by: 'Nurul');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    first.setStock('A+', 2, by: 'Nurul');
    await _settle();
    first.dispose();

    final second = AdminProvider(auditRepository: repo)..connect();
    await _settle();
    // Newest first on the page.
    expect(second.recentActivity.map((e) => e.message), [
      'Stock A+: 1 to 2 units',
      'Stock A+: 24 to 1 units',
    ]);
    second.dispose();
  });
}
