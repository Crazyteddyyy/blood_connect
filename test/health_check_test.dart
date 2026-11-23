import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/health_check.dart';
import 'package:blood_connect/features/appointments/screens/book_appointment_screen.dart';
import 'package:blood_connect/features/appointments/screens/health_check_dialog.dart';
import 'package:blood_connect/features/auth/user_model.dart';

const _donor = UserModel(
  id: 'donor-1',
  name: 'Ali',
  email: 'ali@x.com',
  phone: '1',
  icNumber: '',
  bloodGroup: 'O+',
  dateOfBirth: '2000-01-01',
  role: 'donor',
);

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  group('HealthCheck.evaluate', () {
    final today = DateTime(2026, 11, 20, 15);

    test('all "No" is fine', () {
      final r = HealthCheck.evaluate({}, today);
      expect(r.ok, true);
      expect(r.tryAgainOn, isNull);
    });

    test('one "Yes" means wait that many days from today', () {
      final r = HealthCheck.evaluate({'unwell'}, today);
      expect(r.ok, false);
      expect(r.tryAgainOn, DateTime(2026, 11, 27));
      expect(r.reasons.single.id, 'unwell');
    });

    test('several "Yes": the longest wait counts, listed first', () {
      final r = HealthCheck.evaluate({'unwell', 'tattoo', 'vaccine'}, today);
      expect(r.reasons.map((q) => q.id), ['tattoo', 'vaccine', 'unwell']);
      expect(r.tryAgainOn, DateTime(2026, 11, 20 + 180));
    });

    test('every question has a text, a hint and a wait', () {
      final ids = <String>{};
      for (final q in HealthCheck.questions) {
        expect(ids.add(q.id), true, reason: 'ids are unique');
        expect(q.text, isNotEmpty);
        expect(q.hint, isNotEmpty);
        expect(q.waitDays, greaterThan(0));
      }
    });
  });

  group('the dialog', () {
    Future<bool?> open(WidgetTester tester, {DateTime? now}) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async =>
                    result = await showHealthCheck(context, now: now),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('all No: Continue lets the donor go on', (tester) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => result = await showHealthCheck(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Quick health check'), findsOneWidget);
      expect(
        find.byType(SwitchListTile),
        findsNWidgets(HealthCheck.questions.length),
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(result, true);
    });

    testWidgets('a Yes blocks, says when to come back, and can be changed', (
      tester,
    ) async {
      await open(tester, now: DateTime(2026, 11, 20));
      await tester.tap(find.byType(SwitchListTile).at(3)); // vaccine, 28 days
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Please wait a little'), findsOneWidget);
      expect(
        find.textContaining('You can try again on 18 Dec 2026'),
        findsOneWidget,
      );
      expect(find.textContaining('Your booking was not made'), findsOneWidget);

      // Went wrong? Change the answer and go on.
      await tester.tap(find.text('Change my answers'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SwitchListTile).at(3));
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Quick health check'), findsNothing);
    });

    testWidgets('Cancel backs out', (tester) async {
      await open(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Quick health check'), findsNothing);
    });
  });

  group('booking', () {
    late FakeFirebaseFirestore db;
    late FirestoreAppointmentRepository repo;

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreAppointmentRepository(firestore: db);
    });

    Future<AppointmentFeed> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final feed = AppointmentFeed(repo)..attach(_donor);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<AppointmentFeed>.value(
          value: feed,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const BookAppointmentScreen(),
            routes: {
              '/appointment-detail': (_) =>
                  const Scaffold(body: Text('detail')),
            },
          ),
        ),
      );
      return feed;
    }

    testWidgets('a Yes stops the booking: nothing is saved', (tester) async {
      final feed = await pump(tester);
      await tester.tap(find.text('Confirm Booking'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SwitchListTile).first); // unwell
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      final saved = await tester.runAsync(() => repo.watchAll().first);
      expect(saved, isEmpty);
      feed.dispose();
    });

    testWidgets('all No: the booking is saved and marked as checked', (
      tester,
    ) async {
      final feed = await pump(tester);
      await tester.tap(find.text('Confirm Booking'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );

      final saved = await tester.runAsync(() => repo.watchAll().first);
      expect(saved!.single.healthChecked, true);
      final raw = await tester.runAsync(
        () => db.collection('appointments').get(),
      );
      expect(
        raw!.docs.single.data().keys.toSet(),
        FirestoreAppointmentRepository.fields.toSet(),
      );
      feed.dispose();
    });
  });

  test('an old booking without the field reads as not checked', () async {
    final db = FakeFirebaseFirestore();
    await db.collection('appointments').doc('a1').set({
      'donorId': 'donor-1',
      'centreId': 'hkl',
      'dateTime': DateTime(2026, 12, 1),
      'type': 'wholeBlood',
      'status': 'confirmed',
    });
    final list = await FirestoreAppointmentRepository(firestore: db)
        .watchAll()
        .first;
    expect(list.single.healthChecked, false);
  });
}
