import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/admin/firestore_stock_repository.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/auth/auth_provider.dart';
import 'package:blood_connect/features/hospital/hospital_provider.dart';
import 'package:blood_connect/web/admin/admin_stock_page.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  late FakeFirebaseFirestore db;
  late FirestoreStockRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreStockRepository(firestore: db);
  });

  test('set writes one type and keeps the others', () async {
    await repo.set('A+', 24);
    await repo.set('O-', 3);
    await repo.set('A+', 25);
    expect(await repo.watch().first, {'A+': 25, 'O-': 3});
    final raw = (await db.collection('bloodBank').doc('stock').get()).data()!;
    expect(raw.keys, ['units']);
  });

  test('admin edits stock; the hospital sees it', () async {
    final admin = AdminProvider(stockRepository: repo)..connect();
    final hospital = HospitalProvider(stockRepository: repo)..connect();
    await _settle();
    expect(admin.stock.every((s) => s.units == 0), true);

    admin.setStock('B-', 12, by: 'Admin');
    await _settle();
    expect(admin.stock.firstWhere((s) => s.bloodGroup == 'B-').units, 12);
    expect(
      hospital.bankStock.firstWhere((s) => s.bloodGroup == 'B-').units,
      12,
    );
    expect(
      (await db.collection('bloodBank').doc('stock').get())['units']['B-'],
      12,
    );
    expect(admin.recentActivity.first.message, 'Stock B-: 0 to 12 units');

    // Bad input is refused.
    expect(() => admin.setStock('X+', 1, by: 'Admin'), throwsArgumentError);
    expect(() => admin.setStock('B-', -1, by: 'Admin'), throwsArgumentError);
    expect(() => admin.setStock('B-', 10000, by: 'Admin'), throwsArgumentError);
    admin.dispose();
    hospital.dispose();
  });

  testWidgets('Blood Stock page: plus, minus and Set units', (tester) async {
    tester.view.physicalSize = const Size(1400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final admin = AdminProvider(); // pretend stock: A+ 24, A- 4
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AdminProvider>.value(value: admin),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: AdminStockPage()),
        ),
      ),
    );
    expect(find.text('Blood Stock'), findsOneWidget);
    expect(find.textContaining('low or critical'), findsOneWidget);

    await tester.tap(find.byTooltip('One more A+'));
    await tester.pump();
    expect(admin.stock.first.units, 25);
    await tester.tap(find.byTooltip('One less A+'));
    await tester.pump();
    expect(admin.stock.first.units, 24);

    await tester.tap(find.text('Set units').at(1)); // A-
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.textContaining('whole number'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '20');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(admin.stock[1].units, 20);
  });
}
