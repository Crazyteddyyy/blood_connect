import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/admin/firestore_bank_order_repository.dart';
import 'package:blood_connect/data/admin/firestore_stock_repository.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';
import 'package:blood_connect/web/admin/admin_stock_page.dart';
import 'package:blood_connect/web/bank_page.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  late FakeFirebaseFirestore db;
  late FirestoreBankOrderRepository orders;
  late FirestoreStockRepository stock;

  setUp(() async {
    db = FakeFirebaseFirestore();
    orders = FirestoreBankOrderRepository(firestore: db);
    stock = FirestoreStockRepository(firestore: db);
    await stock.set('O-', 5);
    await stock.set('A+', 2);
  });

  ({AdminProvider admin, HospitalProvider hospital}) pair() {
    final admin = AdminProvider(
      stockRepository: stock,
      bankOrderRepository: orders,
    )..connect();
    final hospital = HospitalProvider(
      hospitalId: 'hkl',
      stockRepository: stock,
      bankOrderRepository: orders,
    )..connect(hospitalName: 'Hospital Kuala Lumpur');
    return (admin: admin, hospital: hospital);
  }

  test('an ask is saved as waiting with the allowed fields', () async {
    final p = pair();
    await _settle();
    final o = p.hospital.askBank('o-', 3);
    expect(o.isWaiting, true);
    await _settle();
    final doc = await db.collection('bankOrders').doc(o.id).get();
    expect(
      doc.data()!.keys.toSet(),
      FirestoreBankOrderRepository.fields.toSet(),
    );
    expect(doc['status'], 'waiting');
    expect(doc['hospitalName'], 'Hospital Kuala Lumpur');
    expect(p.admin.waitingOrders.single.id, o.id);
    p.admin.dispose();
    p.hospital.dispose();
  });

  test('admin sends some: stock goes down, hospital sees the answer', () async {
    final p = pair();
    await _settle();
    final o = p.hospital.askBank('O-', 4);
    await _settle();

    p.admin.sendOrder(o.id, 3, by: 'Admin');
    await _settle();
    expect(p.admin.stockOf('O-'), 2);
    expect(
      (await db.collection('bloodBank').doc('stock').get())['units']['O-'],
      2,
    );
    final mine = p.hospital.bankOrders.single;
    expect(mine.status, BankOrderStatus.sent);
    expect(mine.unitsOffered, 3);
    expect(mine.isFull, false);
    expect(
      p.hospital.bankStock.firstWhere((s) => s.bloodGroup == 'O-').units,
      2,
    );
    expect(
      p.admin.recentActivity.first.message,
      'Sent 3 O- to Hospital Kuala Lumpur',
    );
    p.admin.dispose();
    p.hospital.dispose();
  });

  test('declining leaves the stock alone', () async {
    final p = pair();
    await _settle();
    final o = p.hospital.askBank('O-', 2);
    await _settle();
    p.admin.declineOrder(o.id, by: 'Admin');
    await _settle();
    expect(p.admin.stockOf('O-'), 5);
    expect(p.hospital.bankOrders.single.status, BankOrderStatus.declined);
    p.admin.dispose();
    p.hospital.dispose();
  });

  test('admin cannot send too much, twice, or a bad number', () async {
    final p = pair();
    await _settle();
    final big = p.hospital.askBank('A+', 5); // only 2 in stock
    await _settle();
    expect(() => p.admin.sendOrder(big.id, 3, by: 'A'), throwsStateError);
    expect(() => p.admin.sendOrder(big.id, 0, by: 'A'), throwsArgumentError);
    expect(() => p.admin.sendOrder(big.id, 6, by: 'A'), throwsArgumentError);
    expect(() => p.admin.sendOrder('nope', 1, by: 'A'), throwsArgumentError);
    p.admin.sendOrder(big.id, 2, by: 'A');
    expect(() => p.admin.sendOrder(big.id, 1, by: 'A'), throwsStateError);
    expect(() => p.admin.declineOrder(big.id, by: 'A'), throwsStateError);
    expect(p.admin.stockOf('A+'), 0);
    p.admin.dispose();
    p.hospital.dispose();
  });

  test('a hospital sees only its own asks', () async {
    final p = pair();
    final other = HospitalProvider(
      hospitalId: 'selayang',
      stockRepository: stock,
      bankOrderRepository: orders,
    )..connect(hospitalName: 'Hospital Selayang');
    await _settle();
    p.hospital.askBank('O-', 1);
    other.askBank('A+', 1);
    await _settle();
    expect(p.hospital.bankOrders.single.bloodGroup, 'O-');
    expect(other.bankOrders.single.bloodGroup, 'A+');
    expect(p.admin.waitingOrders.length, 2);
    p.admin.dispose();
    p.hospital.dispose();
    other.dispose();
  });

  testWidgets('admin page: Send all, Send some, Decline', (tester) async {
    tester.view.physicalSize = const Size(1500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final p = pair();
    await tester.runAsync(_settle);
    await tester.runAsync(() async {
      p.hospital.askBank('O-', 2);
      p.hospital.askBank('O-', 4);
      p.hospital.askBank('A+', 9);
      await _settle();
    });
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AdminProvider>.value(value: p.admin),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: AdminStockPage()),
        ),
      ),
    );
    expect(find.text('Waiting for your answer (3)'), findsOneWidget);
    // A+: only 2 in stock for a 9 ask, so its Send all is off.
    expect(
      tester
          .widgetList<FilledButton>(
            find.widgetWithText(FilledButton, 'Send all'),
          )
          .where((b) => b.onPressed == null)
          .length,
      1,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Send all').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sent 2 O-'), findsOneWidget);
    expect(p.admin.stockOf('O-'), 3);

    await tester.tap(find.widgetWithText(TextButton, 'Decline').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Declined the ask'), findsOneWidget);
    await tester.runAsync(_settle);
    p.admin.dispose();
    p.hospital.dispose();
  });

  testWidgets('hospital page shows Waiting, then the answer', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final p = pair();
    await tester.runAsync(_settle);
    await tester.runAsync(() async {
      p.hospital.askBank('O-', 2);
      await _settle();
    });
    await tester.pumpWidget(
      ChangeNotifierProvider<HospitalProvider>.value(
        value: p.hospital,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: BankPage()),
        ),
      ),
    );
    expect(find.text('Waiting for the blood bank'), findsOneWidget);

    await tester.runAsync(() async {
      p.admin.sendOrder(p.admin.waitingOrders.single.id, 2, by: 'Admin');
      await _settle();
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Waiting for the blood bank'), findsNothing);
    expect(find.text('Bank can send all'), findsOneWidget);
    p.admin.dispose();
    p.hospital.dispose();
  });
}
