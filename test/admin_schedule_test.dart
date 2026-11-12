import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';

void main() {
  final now = DateTime(2026, 11, 2, 10);
  DateTime day(int offset) => DateTime(2026, 11, 2 + offset);
  AdminProvider make({
    List<AdminCampaign>? campaigns,
    List<AdminAppointment>? appointments,
    List<DonorRecord>? donors,
  }) =>
      AdminProvider(
        clock: () => now,
        campaigns: campaigns,
        appointments: appointments,
        donors: donors,
      );

  AdminCampaign camp(String id, int start, int end, {DateTime? closedAt}) =>
      AdminCampaign(
        id: id,
        title: 'Drive $id',
        location: 'Somewhere',
        startDate: day(start),
        endDate: day(end),
        closedAt: closedAt,
      );

  group('campaign phases', () {
    test('the mock data has every phase', () {
      final a = make();
      expect(a.totalCampaigns, 5);
      expect(a.countPhase(CampaignPhase.active), 1);
      expect(a.countPhase(CampaignPhase.upcoming), 2);
      expect(a.countPhase(CampaignPhase.ended), 1);
      expect(a.countPhase(CampaignPhase.closed), 1);
    });

    test('day edges: starts today, ends today, ended yesterday', () {
      final a = make(campaigns: [
        camp('startsToday', 0, 3),
        camp('endsToday', -3, 0),
        camp('endedYesterday', -3, -1),
        camp('startsTomorrow', 1, 2),
      ]);
      CampaignPhase p(String id) => a.phaseOf(a.campaignById(id)!);
      expect(p('startsToday'), CampaignPhase.active);
      expect(p('endsToday'), CampaignPhase.active);
      expect(p('endedYesterday'), CampaignPhase.ended);
      expect(p('startsTomorrow'), CampaignPhase.upcoming);
    });

    test('closed beats every other phase', () {
      final a = make(campaigns: [
        camp('c', -3, 3, closedAt: now),
        camp('d', -9, -5, closedAt: now),
      ]);
      expect(a.phaseOf(a.campaignById('c')!), CampaignPhase.closed);
      expect(a.phaseOf(a.campaignById('d')!), CampaignPhase.closed);
    });

    test('newest start first, and filter by phase', () {
      final a = make();
      expect(a.campaigns().map((c) => c.id),
          ['camp-005', 'camp-003', 'camp-002', 'camp-001', 'camp-004']);
      expect(a.campaigns(phase: CampaignPhase.upcoming).map((c) => c.id),
          ['camp-003', 'camp-002']);
    });
  });

  group('validate a new campaign', () {
    String? check({
      String title = 'Drive',
      String place = 'KLCC',
      DateTime? start,
      DateTime? end,
      String description = '',
      List<String> types = const [],
    }) =>
        make().validateCampaign(
          title: title,
          location: place,
          startDate: start ?? day(1),
          endDate: end ?? day(1),
          description: description,
          bloodGroups: types,
        );

    test('a good campaign has no problem', () {
      expect(check(), isNull);
      expect(check(types: ['o+', 'A-']), isNull);
    });

    test('says what is wrong, in words', () {
      expect(check(title: '   '), 'Add a title.');
      expect(check(title: 'x' * 81), contains('title is too long'));
      expect(check(place: ''), 'Add a place.');
      expect(check(place: 'x' * 81), contains('place is too long'));
      expect(check(start: day(-1), end: day(1)),
          'The campaign cannot start in the past.');
      expect(check(start: day(3), end: day(2)),
          'The end date is before the start date.');
      expect(check(description: 'x' * 501), contains('description is too long'));
      expect(check(types: ['Z+']), 'Not a blood type: Z+');
    });

    test('starting today is fine; the time of day does not matter', () {
      expect(check(start: now, end: now), isNull);
      expect(check(start: DateTime(2026, 11, 2, 0, 1), end: DateTime(2026, 11, 2, 23, 59)),
          isNull);
    });
  });

  group('publish and close a campaign', () {
    test('createCampaign cleans the input and writes it to the log', () {
      final a = make();
      final c = a.createCampaign(
        title: '  Sunway Drive  ',
        location: ' Sunway University ',
        startDate: DateTime(2026, 11, 20, 15),
        endDate: DateTime(2026, 11, 21, 9),
        bloodGroups: ['o+', 'O\u2212', 'a+', 'O+'], // mixed case, minus, repeat
        by: 'Nurul Aini',
      );
      expect(c.title, 'Sunway Drive');
      expect(c.location, 'Sunway University');
      expect(c.startDate, day(18));
      expect(c.endDate, day(19));
      expect(c.bloodGroups, ['A+', 'O+', 'O-']); // no repeats, set order
      expect(c.joinedCount, 0);
      expect(a.phaseOf(c), CampaignPhase.upcoming);
      expect(a.totalCampaigns, 6);
      expect(a.recentActivity.first.message,
          'Campaign "Sunway Drive" published');
      expect(a.recentActivity.first.by, 'Nurul Aini');
    });

    test('createCampaign refuses a bad campaign and changes nothing', () {
      final a = make();
      expect(
          () => a.createCampaign(
              title: '',
              location: 'x',
              startDate: day(1),
              endDate: day(1),
              by: 'x'),
          throwsArgumentError);
      expect(a.totalCampaigns, 5);
      expect(a.recentActivity, isEmpty);
    });

    test('closing an active or upcoming campaign works once', () {
      final a = make();
      a.closeCampaign('camp-001', by: 'Nurul Aini');
      expect(a.phaseOf(a.campaignById('camp-001')!), CampaignPhase.closed);
      expect(a.recentActivity.first.message,
          'Campaign "World Blood Donor Day Drive" closed');
      expect(() => a.closeCampaign('camp-001', by: 'x'), throwsStateError);
      a.closeCampaign('camp-002', by: 'Nurul Aini'); // upcoming
      expect(a.countPhase(CampaignPhase.closed), 3);
    });

    test('ended and unknown campaigns cannot be closed', () {
      final a = make();
      expect(() => a.closeCampaign('camp-004', by: 'x'), throwsStateError);
      expect(() => a.closeCampaign('nope', by: 'x'), throwsArgumentError);
      expect(a.recentActivity, isEmpty);
    });
  });

  group('appointments list', () {
    test('mock counts', () {
      final a = make();
      expect(a.totalAppointments, 8);
      expect(a.countAppointments(AppointmentOutcome.confirmed), 5);
      expect(a.countAppointments(AppointmentOutcome.completed), 1);
      expect(a.countAppointments(AppointmentOutcome.noShow), 1);
      expect(a.countAppointments(AppointmentOutcome.cancelled), 1);
    });

    test('soonest first, with centre and status filters', () {
      final a = make();
      final all = a.appointments();
      final times = all.map((x) => x.dateTime).toList();
      expect(times, [...times]..sort());
      expect(all.first.id, 'appt-7'); // two days ago
      expect(a.appointments(centreId: 'hkl').map((x) => x.id),
          ['appt-6', 'appt-3']);
      expect(
          a.appointments(
              centreId: 'pdn', status: AppointmentOutcome.confirmed).length,
          3);
      expect(a.appointmentCentreIds.toSet(), {'pdn', 'hkl', 'hukm'});
    });

    test('only today and earlier can be completed or no-show', () {
      final a = make();
      expect(a.hasStarted(a.appointmentById('appt-1')!), isTrue); // today
      expect(a.hasStarted(a.appointmentById('appt-3')!), isTrue); // later today
      expect(a.hasStarted(a.appointmentById('appt-4')!), isFalse); // tomorrow
    });
  });

  group('appointment warnings', () {
    test('a ready donor has none; a resting donor says when they are ready',
        () {
      final a = make();
      expect(a.appointmentWarning('appt-1'), isNull); // Jayson, ready
      // Farah gave blood 44 days ago, ready after 56: on 14 Nov.
      expect(a.appointmentWarning('appt-5'),
          'Still resting on that day. Ready on 14 Nov.');
      expect(a.appointmentWarning('appt-6'), isNull); // already completed
    });

    test('rest is judged on the day of the booking, not today', () {
      final donors = [
        DonorRecord(
          id: 'r',
          name: 'R',
          email: 'r@x.com',
          bloodGroup: 'O+',
          dateOfBirth: DateTime(1995, 1, 1),
          icNumber: '950101101234',
          phone: '011-12345678',
          lastDonation: day(-50), // ready on day +6
          lastDonationType: DonationType.wholeBlood,
        ),
      ];
      AdminAppointment at(String id, int offset) => AdminAppointment(
            id: id,
            donorId: 'r',
            centreId: 'pdn',
            dateTime: DateTime(2026, 11, 2 + offset, 9),
            type: DonationType.wholeBlood,
          );
      final a = make(
          donors: donors, appointments: [at('early', 5), at('ready', 6)]);
      expect(a.appointmentWarning('early'), isNotNull);
      expect(a.appointmentWarning('ready'), isNull);
    });

    test('warns about a disabled account and about age on the day', () {
      final donors = [
        DonorRecord(
          id: 'old',
          name: 'Old',
          email: 'o@x.com',
          bloodGroup: 'O+',
          dateOfBirth: DateTime(1960, 11, 5), // turns 66 on 5 Nov
          icNumber: '600101101234',
          phone: '011-12345678',
        ),
        DonorRecord(
          id: 'off',
          name: 'Off',
          email: 'f@x.com',
          bloodGroup: 'O+',
          dateOfBirth: DateTime(1995, 1, 1),
          icNumber: '950101101234',
          phone: '011-12345678',
          isActive: false,
        ),
      ];
      AdminAppointment at(String id, String donor, int offset) =>
          AdminAppointment(
            id: id,
            donorId: donor,
            centreId: 'pdn',
            dateTime: DateTime(2026, 11, 2 + offset, 9),
            type: DonationType.wholeBlood,
          );
      final a = make(donors: donors, appointments: [
        at('before', 'old', 2), // 4 Nov: still 65
        at('after', 'old', 3), // 5 Nov: 66
        at('disabled', 'off', 1),
      ]);
      expect(a.appointmentWarning('before'), isNull);
      expect(a.appointmentWarning('after'), 'Outside the age range (18 to 65).');
      expect(a.appointmentWarning('disabled'), 'Account is disabled.');
    });
  });

  group('completing an appointment', () {
    test('records the donation on the donor and starts the rest period', () {
      final a = make();
      final before = a.donorById('dev-001')!;
      expect(before.donationCount, 7);
      a.completeAppointment('appt-1', by: 'Nurul Aini');

      final d = a.donorById('dev-001')!;
      expect(d.donationCount, 8);
      expect(d.lastDonation, DateTime(2026, 11, 2, 9, 30));
      expect(a.statusOf(d), DonorStatus.resting);
      expect(a.restDaysLeft(d), 56);
      expect(a.appointmentById('appt-1')!.status, AppointmentOutcome.completed);
      expect(a.auditFor('dev-001').single.message,
          'Donation recorded: Whole Blood at Pusat Darah Negara');
      expect(a.auditFor('dev-001').single.by, 'Nurul Aini');
    });

    test('uses the booking type for the rest period (platelets: 14 days)', () {
      final a = make();
      a.completeAppointment('appt-2', by: 'x'); // Arjun, platelets
      final d = a.donorById('d-003')!;
      expect(d.lastDonationType, DonationType.platelets);
      expect(a.restDaysLeft(d), 14);
    });

    test('a booking later today never puts the donation in the future', () {
      final a = make();
      a.completeAppointment('appt-3', by: 'x'); // 14:00, now is 10:00
      final d = a.donorById('d-006')!;
      expect(d.lastDonation!.isAfter(now), isFalse);
      expect(a.daysSinceLastDonation(d), 0);
    });

    test('cannot be done twice, early, or for an unknown booking', () {
      final a = make();
      a.completeAppointment('appt-1', by: 'x');
      expect(() => a.completeAppointment('appt-1', by: 'x'), throwsStateError);
      expect(() => a.completeAppointment('appt-4', by: 'x'), throwsStateError);
      expect(a.donorById('d-007')!.donationCount, 3); // tomorrow's: untouched
      expect(() => a.completeAppointment('appt-6', by: 'x'), throwsStateError);
      expect(() => a.completeAppointment('nope', by: 'x'), throwsArgumentError);
    });
  });

  group('no-show and cancel', () {
    test('no-show changes the booking only, not the donor', () {
      final a = make();
      final before = a.donorById('dev-001')!;
      a.markNoShow('appt-1', by: 'Nurul Aini');
      expect(a.appointmentById('appt-1')!.status, AppointmentOutcome.noShow);
      final d = a.donorById('dev-001')!;
      expect(d.donationCount, before.donationCount);
      expect(d.lastDonation, before.lastDonation);
      expect(a.auditFor('dev-001').single.message, contains('Marked as no-show'));
    });

    test('no-show also waits for the day', () {
      expect(() => make().markNoShow('appt-4', by: 'x'), throwsStateError);
    });

    test('cancel works on any day, but only for confirmed bookings', () {
      final a = make();
      a.cancelAppointment('appt-4', by: 'Nurul Aini'); // tomorrow
      expect(a.appointmentById('appt-4')!.status, AppointmentOutcome.cancelled);
      expect(a.auditFor('d-007').single.message,
          contains('Appointment cancelled by admin'));
      expect(() => a.cancelAppointment('appt-4', by: 'x'), throwsStateError);
      expect(() => a.cancelAppointment('appt-6', by: 'x'), throwsStateError);
    });

    test('counts move with every change', () {
      final a = make();
      a.completeAppointment('appt-1', by: 'x');
      a.markNoShow('appt-2', by: 'x');
      a.cancelAppointment('appt-4', by: 'x');
      expect(a.countAppointments(AppointmentOutcome.confirmed), 2);
      expect(a.countAppointments(AppointmentOutcome.completed), 2);
      expect(a.countAppointments(AppointmentOutcome.noShow), 2);
      expect(a.countAppointments(AppointmentOutcome.cancelled), 2);
    });

    test('listeners are told once per change', () {
      final a = make();
      var calls = 0;
      a.addListener(() => calls++);
      a.completeAppointment('appt-1', by: 'x');
      a.closeCampaign('camp-001', by: 'x');
      expect(calls, 2);
    });
  });
}