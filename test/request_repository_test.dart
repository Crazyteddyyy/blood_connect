import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/requests/firestore_request_repository.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';

DonorResponse _answer(
  String id, {
  ResponseStatus status = ResponseStatus.onTheWay,
}) => DonorResponse(
  donorId: id,
  donorName: 'Donor $id',
  bloodGroup: 'O+',
  distanceKm: 2,
  respondedAt: DateTime(2026, 11, 14, 10),
  status: status,
);

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreRequestRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreRequestRepository(firestore: db);
  });

  HospitalRequest request(String id, String hospital) => HospitalRequest(
    id: id,
    hospitalId: hospital,
    bloodGroup: 'O+',
    donorsNeeded: 3,
    urgency: Urgency.high,
    note: 'Hi',
    postedAt: DateTime(2026, 11, 14, 9),
    alertedDonorIds: {'a', 'b'},
  );

  test('post writes exactly the allowed fields', () async {
    final r = request(repo.newId(), 'hkl');
    await repo.post(r);
    final doc = await db.collection('requests').doc(r.id).get();
    expect(
      doc.data()!.keys.toSet(),
      FirestoreRequestRepository.requestFields.toSet(),
    );
  });

  test('watch joins answers to requests, one hospital at a time', () async {
    final a = request('r1', 'hkl');
    final b = request('r2', 'selayang');
    await repo.post(a);
    await repo.post(b);
    await repo.addResponse(a, _answer('d1'));
    await repo.addResponse(b, _answer('d2'));

    final mine = await repo.watch(hospitalId: 'hkl').first;
    expect(mine.map((r) => r.id), ['r1']);
    expect(mine.single.responses.single.donorId, 'd1');
    expect(mine.single.alertedDonorIds, {'a', 'b'});

    final all = await repo.watch().first;
    expect(all.length, 2);
  });

  test('answers have the fields the rules expect', () async {
    final a = request('r1', 'hkl');
    await repo.addResponse(a, _answer('d1'));
    final doc = await db.collection('responses').doc('r1_d1').get();
    expect(
      doc.data()!.keys.toSet(),
      FirestoreRequestRepository.responseFields.toSet(),
    );
  });

  test('close stamps the request and cancels donors on the way', () async {
    final a = request('r1', 'hkl');
    await repo.post(a);
    await repo.addResponse(a, _answer('d1'));
    await repo.addResponse(a, _answer('d2', status: ResponseStatus.arrived));
    await repo.close(a, DateTime(2026, 11, 14, 11));

    final doc = await db.collection('requests').doc('r1').get();
    expect(doc['closedAt'], isA<Timestamp>());
    expect(
      (await db.collection('responses').doc('r1_d1').get())['status'],
      'cancelled',
    );
    expect(
      (await db.collection('responses').doc('r1_d2').get())['status'],
      'arrived',
    );
  });

  test(
    'hospital provider reads, posts and moves donors through the repo',
    () async {
      final seeded = request('r1', 'hkl');
      await repo.post(seeded);
      await repo.addResponse(seeded, _answer('d1'));

      final p = HospitalProvider(repository: repo, donors: const []);
      expect(p.requests, isEmpty);
      p.connect(forHospital: 'hkl');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(p.requests.single.id, 'r1');

      p.markArrived('r1', 'd1');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        (await db.collection('responses').doc('r1_d1').get())['status'],
        'arrived',
      );

      final posted = p.postRequest(
        bloodGroup: 'B+',
        donorsNeeded: 2,
        urgency: Urgency.today,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final doc = await db.collection('requests').doc(posted.id).get();
      expect(doc['hospitalId'], 'hkl');
      expect(doc['bloodGroup'], 'B+');
      p.dispose();
    },
  );

  test('admin provider publishes and closes through the repo', () async {
    final admin = AdminProvider(requestRepository: repo)..connect();
    expect(admin.requests(), isEmpty);

    final r = admin.publishRequest(
      sourceId: AdminProvider.bloodBankId,
      bloodGroup: 'O-',
      donorsNeeded: 2,
      urgency: Urgency.critical,
      by: 'Admin',
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      (await db.collection('requests').doc(r.id).get())['bloodGroup'],
      'O-',
    );
    expect(admin.requests().single.id, r.id);

    admin.closeRequest(r.id, by: 'Admin');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      (await db.collection('requests').doc(r.id).get())['closedAt'],
      isA<Timestamp>(),
    );
    expect(admin.requestById(r.id)!.isClosed, true);
    admin.dispose();
  });
}
