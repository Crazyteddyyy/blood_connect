import 'package:flutter_test/flutter_test.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/admin/admin_provider.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/hospital/hospital_models.dart';

void main() {
  final now = DateTime(2026, 11, 2, 10); // 10:00 on the day
  AdminProvider make({
    List<HospitalRequest>? requests,
    List<AdminAppointment>? appointments,
  }) =>
      AdminProvider(
          clock: () => now, requests: requests, appointments: appointments);

  group('appointments for the Dashboard', () {
    test("today's list: whole day, soonest first, any status", () {
      expect(make().todaysAppointments.map((a) => a.id),
          ['appt-1', 'appt-2', 'appt-3']);
    });

    test('upcoming means confirmed and not yet started', () {
      final a = make();
      // appt-1 (09:30) has passed; appt-2 (11:00), -3, -4, -5 have not.
      expect(a.upcomingAppointments.map((x) => x.id),
          ['appt-2', 'appt-3', 'appt-4', 'appt-5']);
    });

    test('to mark means confirmed and the time has passed', () {
      final a = make();
      expect(a.appointmentsToMark.map((x) => x.id), ['appt-1']);
      a.markNoShow('appt-1', by: 'x');
      expect(a.appointmentsToMark, isEmpty);
    });

    test('a booking exactly now has started but is not overdue', () {
      final a = make(appointments: [
        AdminAppointment(
          id: 'now',
          donorId: 'dev-001',
          centreId: 'pdn',
          dateTime: now,
          type: DonationType.wholeBlood,
        ),
      ]);
      expect(a.upcomingAppointments.length, 1);
      expect(a.appointmentsToMark, isEmpty);
    });

    test('cancelled, completed and no-show are neither', () {
      final a = make();
      expect(a.upcomingAppointments.map((x) => x.id),
          isNot(contains('appt-6'))); // completed
      expect(a.appointmentsToMark.map((x) => x.id),
          isNot(contains('appt-8'))); // cancelled
    });

    test('heads-ups count only upcoming bookings', () {
      final a = make();
      expect(a.appointmentsWithWarnings, 1); // Farah, still resting
      a.setDonorActive('d-007', false, by: 'x'); // Kevin, tomorrow
      expect(a.appointmentsWithWarnings, 2);
      a.cancelAppointment('appt-5', by: 'x');
      expect(a.appointmentsWithWarnings, 1);
    });
  });

  group('a booking whose donor is missing', () {
    AdminProvider orphan() => AdminProvider(
          clock: () => now,
          donors: const [],
          requests: const [],
          appointments: [
            AdminAppointment(
              id: 'lost',
              donorId: 'gone',
              centreId: 'pdn',
              dateTime: DateTime(2026, 11, 3, 9),
              type: DonationType.wholeBlood,
            ),
          ],
        );

    test('shows a heads-up instead of crashing the Dashboard', () {
      final a = orphan();
      expect(a.appointmentWarning('lost'), 'Donor record not found.');
      expect(a.appointmentsWithWarnings, 1);
      expect(a.attentionItems.single.kind, AttentionKind.appointmentWarnings);
    });

    test('but it cannot be completed: there is no donor to update', () {
      final a = AdminProvider(
        clock: () => now,
        donors: const [],
        requests: const [],
        appointments: [
          AdminAppointment(
            id: 'lost',
            donorId: 'gone',
            centreId: 'pdn',
            dateTime: DateTime(2026, 11, 2, 8),
            type: DonationType.wholeBlood,
          ),
        ],
      );
      expect(() => a.completeAppointment('lost', by: 'x'), throwsArgumentError);
      expect(a.appointmentById('lost')!.status, AppointmentOutcome.confirmed);
    });
  });
  group('needs attention', () {
    test('requests first, then to-mark, then heads-ups', () {
      final items = make().attentionItems;
      expect(items.map((i) => i.kind), [
        AttentionKind.requestNeedsDonors, // critical O+
        AttentionKind.requestNeedsDonors, // high B-
        AttentionKind.appointmentsToMark,
        AttentionKind.appointmentWarnings,
      ]);
      expect(items[0].message,
          'Hospital Kuala Lumpur still needs 5 more O+ donors');
      expect(items[0].count, 5);
      expect(items[1].message, 'Hospital Selayang still needs 1 more B- donor');
      expect(items[2].message,
          '1 appointment is waiting to be marked Completed or No-show');
      expect(items[3].message,
          '1 upcoming appointment has a heads-up about the donor');
    });

    test('the most urgent request comes first, then the newest', () {
      // Different blood types, so each line can be told apart.
      HospitalRequest r(String type, Urgency u, int minutesAgo) =>
          HospitalRequest(
            id: type,
            hospitalId: 'hkl',
            bloodGroup: type,
            donorsNeeded: 2,
            urgency: u,
            postedAt: now.subtract(Duration(minutes: minutesAgo)),
          );
      final a = make(requests: [
        r('O-', Urgency.today, 90),
        r('AB+', Urgency.high, 30),
        r('B+', Urgency.critical, 60),
        r('A+', Urgency.critical, 5),
      ], appointments: []);
      final types = a.attentionItems
          .map((i) => RegExp(r'more (\S+) ').firstMatch(i.message)!.group(1))
          .toList();
      // critical (newest first), then high, then today.
      expect(types, ['A+', 'B+', 'AB+', 'O-']);
    });

    test('plural words follow the number', () {
      final two = make(appointments: [
        for (var i = 0; i < 2; i++)
          AdminAppointment(
            id: 'past$i',
            donorId: 'dev-001',
            centreId: 'pdn',
            dateTime: DateTime(2026, 11, 2, 8 + i),
            type: DonationType.wholeBlood,
          ),
      ], requests: []);
      expect(two.attentionItems.single.message,
          '2 appointments are waiting to be marked Completed or No-show');
    });
    test('all clear when there is nothing to do', () {
      expect(make(requests: [], appointments: []).attentionItems, isEmpty);
    });

    test('it follows the work: finish a job and its line goes', () {
      final a = make();
      expect(a.attentionItems.length, 4);
      a.closeRequest('req-001', by: 'x');
      expect(a.attentionItems.length, 3);
      a.completeAppointment('appt-1', by: 'x');
      expect(a.attentionItems.length, 2);
      a.cancelAppointment('appt-5', by: 'x');
      expect(a.attentionItems.length, 1);
      expect(a.attentionItems.single.kind, AttentionKind.requestNeedsDonors);
    });

    test('a fulfilled or closed request never asks for attention', () {
      final a = make();
      final messages = a.attentionItems.map((i) => i.message).join('|');
      expect(messages, isNot(contains('A+'))); // fulfilled
      expect(messages, isNot(contains('B+'))); // closed
    });
  });
}