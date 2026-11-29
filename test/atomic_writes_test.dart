import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/admin/firestore_bank_order_repository.dart';
import 'package:blood_connect/data/admin/firestore_donor_repository.dart';
import 'package:blood_connect/data/admin/firestore_stock_repository.dart';
import 'package:blood_connect/features/admin/bank_order_repository.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  group('stock', () {
    test('two admins pressing + at once both count', () async {
      final repo = FirestoreStockRepository(firestore: db);
      await repo.set('O+', 5);
      await Future.wait([repo.adjust('O+', 1), repo.adjust('O+', 1)]);
      expect((await repo.watch().first)['O+'], 7);
    });

    test('minus takes units away and keeps the other types', () async {
      final repo = FirestoreStockRepository(firestore: db);
      await repo.set('O+', 5);
      await repo.set('A+', 9);
      await repo.adjust('O+', -2);
      expect(await repo.watch().first, {'O+': 3, 'A+': 9});
    });
  });

  group('donation count', () {
    Future<void> seed() async {
      await db.collection('users').doc('d1').set({
        'name': 'Ali',
        'role': 'donor',
        'isActive': true,
        'bloodGroup': 'O+',
        'donationCount': 4,
      });
      await db.collection('appointments').doc('a1').set({
        'donorId': 'd1',
        'status': 'confirmed',
      });
    }

    Future<int> count() async =>
        (await db.collection('users').doc('d1').get())['donationCount'] as int;

    test('adds one and completes the booking in one step', () async {
      await seed();
      await FirestoreDonorRepository(firestore: db).recordDonation(
        'd1',
        at: DateTime(2026, 11, 1),
        type: DonationType.wholeBlood,
        appointmentId: 'a1',
      );
      expect(await count(), 5);
      expect(
        (await db.collection('appointments').doc('a1').get())['status'],
        'completed',
      );
    });

    test('a booking already completed adds nothing', () async {
      await seed();
      final repo = FirestoreDonorRepository(firestore: db);
      for (var i = 0; i < 2; i++) {
        await repo.recordDonation(
          'd1',
          at: DateTime(2026, 11, 1),
          type: DonationType.wholeBlood,
          appointmentId: 'a1',
        );
      }
      expect(await count(), 5);
    });
  });

  group('answering a blood ask', () {
    late FirestoreBankOrderRepository orders;

    BankOrder order() => BankOrder(
      id: 'o1',
      bloodGroup: 'O+',
      unitsAsked: 5,
      unitsOffered: 0,
      askedAt: DateTime(2026, 11, 1),
      hospitalId: 'h1',
      hospitalName: 'HKL',
    );

    Future<void> seed(int stock) async {
      orders = FirestoreBankOrderRepository(firestore: db);
      await FirestoreStockRepository(firestore: db).set('O+', stock);
      await orders.add(order());
    }

    Future<int> stockNow() async =>
        ((await db.collection('bloodBank').doc('stock').get())['units']
                as Map)['O+']
            as int;

    test('sending takes the units off the stock', () async {
      await seed(8);
      await orders.send(order(), sent: 3, newStock: 5);
      expect(await stockNow(), 5);
      final doc = await db.collection('bankOrders').doc('o1').get();
      expect(doc['status'], 'sent');
      expect(doc['unitsOffered'], 3);
    });

    test('a second admin answering the same ask is refused', () async {
      await seed(8);
      await orders.send(order(), sent: 3, newStock: 5);
      await expectLater(
        orders.send(order(), sent: 3, newStock: 2),
        throwsA(isA<OrderConflict>()),
      );
      expect(await stockNow(), 5);
    });

    test(
      'the stock cannot go below zero, even if this screen was old',
      () async {
        await seed(2);
        await expectLater(
          orders.send(order(), sent: 5, newStock: 0),
          throwsA(isA<OrderConflict>()),
        );
        expect(await stockNow(), 2);
        expect(
          (await db.collection('bankOrders').doc('o1').get())['status'],
          'waiting',
        );
      },
    );
  });
}
