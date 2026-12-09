import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/appointments/screens/past_appointment_detail_screen.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/home/donor_progress.dart';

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

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreAppointmentRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreAppointmentRepository(firestore: db);
  });

  Future<void> seed(DateTime when, DonationType type) => repo.book(
    AdminAppointment(
      id: repo.newId(),
      donorId: 'donor-1',
      centreId: 'pdn',
      dateTime: when,
      type: type,
      status: AppointmentOutcome.completed,
    ),
  );

  Future<AppointmentFeed> open(WidgetTester tester, AppointmentModel a) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final feed = AppointmentFeed(repo)..attach(_donor);
    await tester.runAsync(_settle);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppointmentFeed>.value(
        value: feed,
        child: MaterialApp(
          // A fresh app each call, so a second call opens a new route.
          key: UniqueKey(),
          theme: AppTheme.light,
          onGenerateRoute: (_) => MaterialPageRoute(
            settings: RouteSettings(arguments: a),
            builder: (_) => const PastAppointmentDetailScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    return feed;
  }

  AppointmentModel past(DateTime when, DonationType type) => AppointmentModel(
    id: 'x',
    centreId: 'pdn',
    centreName: 'Pusat Darah Negara',
    centreAddress: '',
    dateTime: when,
    donationType: type,
    status: AppointmentStatus.completed,
    bloodGroup: 'O+',
  );

  testWidgets('an old donation shows the rest from the newest donation', (
    tester,
  ) async {
    final now = DateTime.now();
    final old = now.subtract(const Duration(days: 90));
    final recent = now.subtract(const Duration(days: 10));
    await tester.runAsync(() async {
      await seed(old, DonationType.wholeBlood);
      await seed(recent, DonationType.wholeBlood);
    });

    final feed = await open(tester, past(old, DonationType.wholeBlood));
    final next = _day(recent).add(const Duration(days: 56));
    expect(find.text('Now eligible ✅'), findsNothing);
    expect(find.text('${shortDate(next)} ${next.year}'), findsOneWidget);
    feed.dispose();
  });

  testWidgets('a rested donor is shown as eligible now', (tester) async {
    final old = DateTime.now().subtract(const Duration(days: 90));
    await tester.runAsync(() => seed(old, DonationType.wholeBlood));

    final feed = await open(tester, past(old, DonationType.wholeBlood));
    expect(find.text('Now eligible ✅'), findsOneWidget);
    feed.dispose();
  });

  testWidgets('the amount matches History for each donation type', (
    tester,
  ) async {
    for (final (type, ml) in [
      (DonationType.wholeBlood, 450),
      (DonationType.platelets, 250),
      (DonationType.plasma, 600),
    ]) {
      final when = DateTime.now().subtract(const Duration(days: 120));
      final feed = await open(tester, past(when, type));
      expect(find.text('$ml mL'), findsOneWidget, reason: type.name);
      expect(AppointmentFeed.volumeFor(type), ml);
      feed.dispose();
    }
  });
}
