import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/app/routes.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/admin/firestore_donor_repository.dart';
import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/appointments/appointment_repository.dart';
import 'package:blood_connect/features/appointments/screens/book_appointment_screen.dart';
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

final _now = DateTime(2026, 11, 14, 10);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  late FakeFirebaseFirestore db;
  late FirestoreAppointmentRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreAppointmentRepository(firestore: db);
  });

  test(
    'book writes exactly the allowed fields; both watchers read it',
    () async {
      final a = AdminAppointment(
        id: repo.newId(),
        donorId: 'donor-1',
        centreId: 'hkl',
        dateTime: DateTime(2026, 12, 1, 10),
        type: DonationType.platelets,
      );
      await repo.book(a);
      await repo.book(
        AdminAppointment(
          id: repo.newId(),
          donorId: 'donor-2',
          centreId: 'pdn',
          dateTime: DateTime(2026, 12, 2, 10),
          type: DonationType.wholeBlood,
        ),
      );
      final doc = await db.collection('appointments').doc(a.id).get();
      expect(
        doc.data()!.keys.toSet(),
        FirestoreAppointmentRepository.fields.toSet(),
      );
      expect((await repo.watchAll().first).length, 2);
      final mine = await repo.watchForDonor('donor-1').first;
      expect(mine.single.type, DonationType.platelets);
      expect(mine.single.status, AppointmentOutcome.confirmed);
    },
  );

  test('feed: book, list, reschedule, cancel', () async {
    final feed = AppointmentFeed(repo, clock: () => _now)..attach(_donor);
    await _settle();
    expect(feed.loaded, true);
    expect(feed.upcoming, isEmpty);

    final booked = await feed.book(
      BookingRequest(
        centreId: 'hkl',
        type: DonationType.wholeBlood,
        at: DateTime(2026, 12, 1, 10),
      ),
    );
    expect(booked, isNotNull);
    expect(booked!.centreName, 'Hospital Kuala Lumpur');
    await _settle();
    expect(feed.upcoming.single.id, booked.id);
    expect(feed.upcoming.single.bloodGroup, 'O+');

    expect(await feed.reschedule(booked.id, DateTime(2026, 12, 5, 14)), true);
    await _settle();
    expect(feed.upcoming.single.dateTime, DateTime(2026, 12, 5, 14));

    expect(await feed.cancel(booked.id), true);
    await _settle();
    expect(feed.upcoming, isEmpty);
    expect(feed.past, isEmpty); // cancelled ones are not "done"
    feed.dispose();
  });

  test('feed refuses a time in the past', () async {
    final feed = AppointmentFeed(repo, clock: () => _now)..attach(_donor);
    await _settle();
    final r = await feed.book(
      BookingRequest(
        centreId: 'hkl',
        type: DonationType.wholeBlood,
        at: DateTime(2026, 11, 1, 10),
      ),
    );
    expect(r, isNull);
    expect(feed.error, 'Pick a time in the future.');
    feed.dispose();
  });

  test(
    'admin sees the booking, completing it saves status and donation',
    () async {
      await db.collection('users').doc('donor-1').set({
        'name': 'Ali',
        'email': 'ali@x.com',
        'phone': '1',
        'icNumber': '',
        'bloodGroup': 'O+',
        'dateOfBirth': '2000-01-01',
        'role': 'donor',
        'isActive': true,
      });
      final feed = AppointmentFeed(repo, clock: () => _now)..attach(_donor);
      await _settle();
      final booked = (await feed.book(
        BookingRequest(
          centreId: 'hkl',
          type: DonationType.wholeBlood,
          at: DateTime(2026, 11, 14, 11),
        ),
      ))!;

      final admin = AdminProvider(
        clock: () => _now,
        appointmentRepository: repo,
        donorRepository: FirestoreDonorRepository(firestore: db),
      )..connect();
      await _settle();
      expect(admin.appointments().single.id, booked.id);

      admin.completeAppointment(booked.id, by: 'Admin');
      await _settle();
      expect(
        (await db.collection('appointments').doc(booked.id).get())['status'],
        'completed',
      );
      final user = (await db.collection('users').doc('donor-1').get()).data()!;
      expect(user['donationCount'], 1);
      expect(user['lastDonationType'], 'wholeBlood');
      expect(user['lastDonation'], isA<Timestamp>());

      // The donor's phone now lists it as done.
      expect(feed.past.single.id, booked.id);
      admin.dispose();
      feed.dispose();
    },
  );

  testWidgets('Book screen saves the booking and opens its detail', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final feed = AppointmentFeed(repo, clock: () => DateTime.now())
      ..attach(_donor);
    await tester.runAsync(_settle);

    String? shown;
    await tester.pumpWidget(
      ChangeNotifierProvider<AppointmentFeed>.value(
        value: feed,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const BookAppointmentScreen(),
          onGenerateRoute: (s) {
            if (s.name == AppRoutes.appointmentDetail) {
              final appt = (s.arguments as Map)['appt'] as AppointmentModel;
              shown = appt.centreName;
              return MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('detail')),
                settings: s,
              );
            }
            return null;
          },
        ),
      ),
    );
    await tester.tap(find.text('Confirm Booking'));
    // The health questions come first. Nothing to flag: just continue.
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Quick health check'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.runAsync(_settle);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(shown, 'Pusat Darah Negara');
    expect(find.text('detail'), findsOneWidget);
    final saved = await tester.runAsync(
      () => db
          .collection('appointments')
          .where('donorId', isEqualTo: 'donor-1')
          .get(),
    );
    expect(saved!.docs.single['centreId'], 'pdn');
    expect(saved.docs.single['status'], 'confirmed');
    feed.dispose();
  });

  testWidgets('back from the detail page after booking returns to the tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final feed = AppointmentFeed(repo, clock: () => DateTime.now())
      ..attach(_donor);
    await tester.runAsync(_settle);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppointmentFeed>.value(
        value: feed,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const BookAppointmentScreen(),
                  ),
                ),
                child: const Text('appointments tab'),
              ),
            ),
          ),
          onGenerateRoute: (s) => s.name == AppRoutes.appointmentDetail
              ? MaterialPageRoute<void>(
                  builder: (ctx) => Scaffold(
                    body: TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('detail back'),
                    ),
                  ),
                  settings: s,
                )
              : null,
        ),
      ),
    );
    await tester.tap(find.text('appointments tab'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Booking'));
    // The health questions come first. Nothing to flag: just continue.
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Quick health check'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.runAsync(_settle);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('detail back'), findsOneWidget);

    await tester.tap(find.text('detail back'));
    await tester.pumpAndSettle();
    expect(find.text('appointments tab'), findsOneWidget); // not a black screen
    feed.dispose();
  });
}
