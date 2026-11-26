import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/data/requests/firestore_request_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/appointments/screens/book_appointment_screen.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/emergency/emergency_feed.dart';
import 'package:blood_connect/features/emergency/screens/emergency_screen.dart';
import 'package:blood_connect/features/history/screens/history_screen.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';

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

  Future<void> seedDonation(
    DateTime when, {
    DonationType type = DonationType.wholeBlood,
    String centre = 'hkl',
    AppointmentOutcome status = AppointmentOutcome.completed,
  }) => repo.book(
    AdminAppointment(
      id: repo.newId(),
      donorId: 'donor-1',
      centreId: centre,
      dateTime: when,
      type: type,
      status: status,
    ),
  );

  test('donations are the completed appointments, newest first', () async {
    await seedDonation(DateTime(2026, 5, 1, 10));
    await seedDonation(
      DateTime(2026, 9, 1, 10),
      type: DonationType.platelets,
      centre: 'pdn',
    );
    await seedDonation(
      DateTime(2026, 10, 1, 10),
      status: AppointmentOutcome.cancelled,
    );
    await seedDonation(
      DateTime(2026, 11, 1, 10),
      status: AppointmentOutcome.confirmed,
    );

    final feed = AppointmentFeed(repo)..attach(_donor);
    await _settle();
    final d = feed.donations;
    expect(d.length, 2);
    expect(d.first.dateTime, DateTime(2026, 9, 1, 10));
    expect(d.first.donationType, DonationType.platelets);
    expect(d.first.centreName, 'Pusat Darah Negara');
    expect(d.first.volumeMl, 250);
    expect(d.last.volumeMl, 450);
    expect(d.first.bloodGroup, 'O+');
    feed.dispose();
  });

  testWidgets('History lists real donations, or says there are none', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final feed = AppointmentFeed(repo)..attach(_donor);
    await tester.runAsync(_settle);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppointmentFeed>.value(
        value: feed,
        child: MaterialApp(theme: AppTheme.light, home: const HistoryScreen()),
      ),
    );
    expect(find.text('No donations yet'), findsOneWidget);

    await tester.runAsync(() async {
      await seedDonation(DateTime(2026, 9, 1, 10), centre: 'hkl');
      await _settle();
    });
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('No donations yet'), findsNothing);
    expect(find.textContaining('Hospital Kuala Lumpur'), findsWidgets);
    feed.dispose();
  });

  testWidgets('Book screen warns while resting and refuses a day too soon', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    await tester.runAsync(() => seedDonation(yesterday));
    final feed = AppointmentFeed(repo)..attach(_donor);
    await tester.runAsync(_settle);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppointmentFeed>.value(
        value: feed,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const BookAppointmentScreen(),
        ),
      ),
    );
    expect(find.text('You are still resting'), findsOneWidget);
    expect(find.text('You are eligible to donate'), findsNothing);

    // The form no longer starts inside the 56-day rest (a week away): it
    // starts on the day the rest ends, so confirming goes on to the health
    // questions instead of being refused.
    await tester.tap(find.text('Confirm Booking'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('You are still resting. Pick'), findsNothing);
    expect(find.text('Quick health check'), findsOneWidget);
    final booked = await tester.runAsync(
      () => repo.watchForDonor('donor-1').first,
    );
    expect(
      booked!.where((a) => a.status == AppointmentOutcome.confirmed),
      isEmpty,
    );
    feed.dispose();
  });

  testWidgets('Emergency screen: just donated means not eligible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await seedDonation(DateTime.now().subtract(const Duration(days: 2)));
      await FirestoreRequestRepository(firestore: db).post(
        HospitalRequest(
          id: 'r1',
          hospitalId: 'hkl',
          hospitalName: 'Hospital Kuala Lumpur',
          bloodGroup: 'O+',
          donorsNeeded: 2,
          urgency: Urgency.high,
          postedAt: DateTime.now(),
        ),
      );
    });
    final appts = AppointmentFeed(repo)..attach(_donor);
    final emergency = EmergencyFeed(FirestoreRequestRepository(firestore: db))
      ..attach(_donor);
    await tester.runAsync(_settle);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppointmentFeed>.value(value: appts),
          ChangeNotifierProvider<EmergencyFeed>.value(value: emergency),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EmergencyScreen(showMap: false),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('O+ blood needed'), findsOneWidget);
    expect(find.text('Not a match right now'), findsOneWidget);
    expect(find.text('Not Eligible Right Now'), findsOneWidget);
    expect(find.text('I Will Donate'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    appts.dispose();
    emergency.dispose();
  });
}
