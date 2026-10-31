import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/core/theme/app_theme.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/history/donation_record_model.dart';
import 'package:blood_connect/features/home/donor_progress.dart';
import 'package:blood_connect/features/home/widgets/donor_status_cards.dart';

DonationRecord _don(DateTime when, DonationType type) => DonationRecord(
      id: 'x',
      centreName: 'HKL',
      centreAddress: 'KL',
      dateTime: when,
      donationType: type,
      volumeMl: 500,
      bloodGroup: 'O+',
    );

void main() {
  setUpAll(() async {
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf'));
    await loader.load();
  });

  group('eligibility', () {
    test('whole blood needs 56 rest days', () {
      final s = EligibilityStatus(
        [_don(DateTime(2026, 10, 1), DonationType.wholeBlood)],
        now: DateTime(2026, 10, 31),
      );
      expect(s.canDonate, isFalse);
      expect(s.daysLeft, 26);
      expect(s.nextDate, DateTime(2026, 11, 26));
    });

    test('ready once the rest days pass', () {
      final s = EligibilityStatus(
        [_don(DateTime(2026, 10, 1), DonationType.platelets)],
        now: DateTime(2026, 10, 31),
      );
      expect(s.canDonate, isTrue);
      expect(s.progress, 1.0);
    });

    test('uses the newest donation, whatever the list order', () {
      final s = EligibilityStatus([
        _don(DateTime(2026, 1, 1), DonationType.wholeBlood),
        _don(DateTime(2026, 10, 25), DonationType.plasma),
      ], now: DateTime(2026, 10, 31));
      expect(s.daysLeft, 22);
    });

    test('no donations yet means ready', () {
      expect(EligibilityStatus([]).canDonate, isTrue);
    });
  });

  test('donor levels', () {
    expect(DonorLevel.forCount(0).name, 'New Donor');
    expect(DonorLevel.forCount(7).name, 'Silver');
    expect(DonorLevel.nextAfter(DonorLevel.forCount(7))!.name, 'Gold');
    expect(DonorLevel.nextAfter(DonorLevel.forCount(25)), isNull);
  });

  test('countdown label', () {
    final now = DateTime(2026, 10, 31, 9);
    expect(countdownLabel(DateTime(2026, 10, 31, 15), now: now), 'Today');
    expect(countdownLabel(DateTime(2026, 11, 1, 8), now: now), 'Tomorrow');
    expect(countdownLabel(DateTime(2026, 11, 10), now: now), 'In 10 days');
  });

  testWidgets('home status cards render with the real theme', (tester) async {
    final appt = nextAppointment(AppointmentModel.mockUpcoming);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            NextAppointmentCard(appointment: appt),
            const NextAppointmentCard(appointment: null),
            EligibilityCard(
              status: EligibilityStatus(
                [_don(DateTime.now(), DonationType.wholeBlood)],
              ),
              hasBooking: false,
            ),
            EligibilityCard(
              status: EligibilityStatus(DonationRecord.mock),
              hasBooking: false,
            ),
            const DonorBadgeCard(donations: 7),
          ]),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.text('Next Appointment'), findsOneWidget);
    expect(find.text('No upcoming appointment'), findsOneWidget);
    expect(find.text('56'), findsOneWidget); // fresh donation: 56 days left
    expect(find.text('Silver Donor'), findsOneWidget);
    expect(find.text('3 more donations to reach Gold'), findsOneWidget);

    // Tapping the badge explains the levels.
    await tester.tap(find.text('Silver Donor'));
    await tester.pumpAndSettle();
    expect(find.text('Donor Levels'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
  });
}
