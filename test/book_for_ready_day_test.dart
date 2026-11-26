import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/appointments/screens/book_appointment_screen.dart';
import 'package:blood_connect/features/auth/user_model.dart';
import 'package:blood_connect/features/history/donation_record_model.dart';
import 'package:blood_connect/features/home/donor_progress.dart';
import 'package:blood_connect/features/home/widgets/donor_status_cards.dart';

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

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The date as the booking screen writes it: "5 December 2026".
String _written(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

DateTime _day(int daysFromNow) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day + daysFromNow);
}

DonationRecord _donation(DateTime when) => DonationRecord(
  id: 'x',
  centreName: 'HKL',
  centreAddress: 'KL',
  dateTime: when,
  donationType: DonationType.wholeBlood,
  volumeMl: 450,
  bloodGroup: 'O+',
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  group('the button on the Eligibility card', () {
    Future<List<Object?>> pump(
      WidgetTester tester, {
      required EligibilityStatus status,
      required bool hasBooking,
    }) async {
      final asked = <Object?>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: EligibilityCard(status: status, hasBooking: hasBooking),
          ),
          onGenerateRoute: (s) {
            asked.add(s.arguments);
            return MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('booking screen')),
              settings: s,
            );
          },
        ),
      );
      return asked;
    }

    testWidgets('a resting donor with no booking can book for the ready day', (
      tester,
    ) async {
      final status = EligibilityStatus([_donation(DateTime.now())]);
      final asked = await pump(tester, status: status, hasBooking: false);
      final ready = status.nextDate!;
      expect(find.byKey(const Key('bookForReadyDay')), findsOneWidget);
      expect(find.text('Book for ${shortDate(ready)}'), findsOneWidget);
      expect(find.text('Book a donation'), findsNothing);

      await tester.tap(find.byKey(const Key('bookForReadyDay')));
      await tester.pumpAndSettle();
      expect(find.text('booking screen'), findsOneWidget);
      // The ready day goes to the booking screen.
      expect(asked.last, ready);
    });

    testWidgets('no button when the donor is already booked', (tester) async {
      await pump(
        tester,
        status: EligibilityStatus([_donation(DateTime.now())]),
        hasBooking: true,
      );
      expect(find.byKey(const Key('bookForReadyDay')), findsNothing);
    });

    testWidgets('a rested donor gets the normal Book a donation button', (
      tester,
    ) async {
      await pump(tester, status: EligibilityStatus([]), hasBooking: false);
      expect(find.byKey(const Key('bookForReadyDay')), findsNothing);
      expect(find.text('Book a donation'), findsOneWidget);
    });
  });

  group('the booking screen starts on the right day', () {
    late FakeFirebaseFirestore db;
    late FirestoreAppointmentRepository repo;

    setUp(() {
      db = FakeFirebaseFirestore();
      repo = FirestoreAppointmentRepository(firestore: db);
    });

    /// Opens the booking screen like a button would, with [asked] as the day.
    Future<AppointmentFeed> open(
      WidgetTester tester, {
      DateTime? lastDonation,
      DateTime? asked,
    }) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      if (lastDonation != null) {
        await tester.runAsync(
          () => repo.book(
            AdminAppointment(
              id: repo.newId(),
              donorId: 'donor-1',
              centreId: 'hkl',
              dateTime: lastDonation,
              type: DonationType.wholeBlood,
              status: AppointmentOutcome.completed,
            ),
          ),
        );
      }
      final feed = AppointmentFeed(repo)..attach(_donor);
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
                      settings: RouteSettings(arguments: asked),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return feed;
    }

    testWidgets('on the day the donor asked for', (tester) async {
      final feed = await open(tester, asked: _day(30));
      expect(find.text(_written(_day(30))), findsOneWidget);
      feed.dispose();
    });

    testWidgets('a rested donor, no day asked: the usual week ahead', (
      tester,
    ) async {
      final feed = await open(tester);
      expect(find.text(_written(_day(7))), findsOneWidget);
      feed.dispose();
    });

    testWidgets('a resting donor starts on the day the rest ends', (
      tester,
    ) async {
      // Gave 10 days ago: whole blood needs 56, so ready in 46 days.
      final feed = await open(tester, lastDonation: _day(-10), asked: _day(46));
      expect(find.text(_written(_day(46))), findsOneWidget);
      expect(find.text('You are still resting'), findsOneWidget);
      feed.dispose();
    });

    testWidgets('a resting donor with no day asked still starts on that day', (
      tester,
    ) async {
      final feed = await open(tester, lastDonation: _day(-10));
      // The old start (a week ahead) was inside the rest period.
      expect(find.text(_written(_day(46))), findsOneWidget);
      expect(find.text(_written(_day(7))), findsNothing);
      feed.dispose();
    });

    testWidgets('a day inside the rest period is moved to the ready day', (
      tester,
    ) async {
      final feed = await open(tester, lastDonation: _day(-10), asked: _day(12));
      expect(find.text(_written(_day(46))), findsOneWidget);
      expect(find.text(_written(_day(12))), findsNothing);
      feed.dispose();
    });

    testWidgets('the screen still opens with no arguments at all', (
      tester,
    ) async {
      final feed = await open(tester);
      expect(find.text('Confirm Booking'), findsOneWidget);
      expect(tester.takeException(), isNull);
      feed.dispose();
    });
  });
}
