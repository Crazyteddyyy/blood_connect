import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blood_connect/data/appointments/firestore_appointment_repository.dart';
import 'package:blood_connect/features/admin/admin_models.dart';
import 'package:blood_connect/features/appointments/appointment_feed.dart';
import 'package:blood_connect/features/appointments/appointment_model.dart';
import 'package:blood_connect/features/appointments/appointment_repository.dart';
import 'package:blood_connect/features/auth/user_model.dart';

UserModel _donor(String id) => UserModel(
  id: id,
  name: 'Donor $id',
  email: '$id@x.com',
  phone: '011-12345678',
  icNumber: '950101101234',
  bloodGroup: 'O+',
  dateOfBirth: '1995-01-01',
  role: 'donor',
);

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreAppointmentRepository repo;
  final at = DateTime.now().add(const Duration(days: 10));
  final slot = DateTime(at.year, at.month, at.day, 10);

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = FirestoreAppointmentRepository(firestore: db);
  });

  AdminAppointment appt(
    String id,
    String donor, {
    DateTime? when,
    String centre = 'pdn',
  }) => AdminAppointment(
    id: id,
    donorId: donor,
    centreId: centre,
    dateTime: when ?? slot,
    type: DonationType.wholeBlood,
  );

  Future<int> placesTaken(DateTime when, {String centre = 'pdn'}) async {
    final d = await db
        .collection('appointmentSlots')
        .doc(AppointmentSlots.idFor(centre, when))
        .get();
    return (d.data()?['count'] as num?)?.toInt() ?? 0;
  }

  group('one booking at a time', () {
    test('a second booking while the first is ahead is refused', () async {
      await repo.book(appt('a1', 'd1'));
      await expectLater(
        repo.book(appt('a2', 'd1', when: slot.add(const Duration(days: 1)))),
        throwsA(isA<AlreadyBooked>()),
      );
      expect((await db.collection('appointments').get()).docs.length, 1);
      expect(await placesTaken(slot), 1);
    });

    test('another donor can still book the same time', () async {
      await repo.book(appt('a1', 'd1'));
      await repo.book(appt('a2', 'd2'));
      expect(await placesTaken(slot), 2);
    });

    test('after cancelling, the donor can book again', () async {
      await repo.book(appt('a1', 'd1'));
      await repo.setStatus('a1', AppointmentOutcome.cancelled);
      expect(await placesTaken(slot), 0);
      await repo.book(
        appt('a2', 'd1', when: slot.add(const Duration(days: 1))),
      );
      expect(
        (await db.collection('bookingLocks').doc('d1').get())['appointmentId'],
        'a2',
      );
    });

    test('after the donation is recorded, the donor can book again', () async {
      await repo.book(appt('a1', 'd1'));
      await repo.setStatus('a1', AppointmentOutcome.completed);
      expect(
        (await db.collection('bookingLocks').doc('d1').get()).exists,
        false,
      );
      await repo.book(
        appt('a2', 'd1', when: slot.add(const Duration(days: 1))),
      );
    });

    test('a booking whose time has passed does not block a new one', () async {
      final past = DateTime.now().subtract(const Duration(days: 3));
      await db.collection('appointments').doc('old').set({
        'donorId': 'd1',
        'centreId': 'pdn',
        'dateTime': Timestamp.fromDate(past),
        'type': 'wholeBlood',
        'status': 'confirmed',
      });
      await db.collection('bookingLocks').doc('d1').set({
        'appointmentId': 'old',
      });
      await repo.book(appt('a2', 'd1'));
    });
  });

  group('slot limit', () {
    test('the 6th donor in a slot is refused', () async {
      for (var i = 1; i <= AppointmentSlots.capacity; i++) {
        await repo.book(appt('a$i', 'd$i'));
      }
      expect(await placesTaken(slot), 5);
      await expectLater(repo.book(appt('a6', 'd6')), throwsA(isA<SlotFull>()));
      expect(await placesTaken(slot), 5);
      expect(
        (await db.collection('appointments').doc('a6').get()).exists,
        false,
      );
    });

    test('a different time or centre is a different slot', () async {
      for (var i = 1; i <= 5; i++) {
        await repo.book(appt('a$i', 'd$i'));
      }
      await repo.book(
        appt('b1', 'd6', when: slot.add(const Duration(hours: 1))),
      );
      await repo.book(appt('c1', 'd7', centre: 'klcc'));
    });

    test('cancelling frees a place for someone else', () async {
      for (var i = 1; i <= 5; i++) {
        await repo.book(appt('a$i', 'd$i'));
      }
      await repo.setStatus('a3', AppointmentOutcome.cancelled);
      await repo.book(appt('a6', 'd6'));
      expect(await placesTaken(slot), 5);
    });

    test('moving a booking changes both slots', () async {
      await repo.book(appt('a1', 'd1'));
      final later = slot.add(const Duration(days: 2));
      await repo.reschedule('a1', later);
      expect(await placesTaken(slot), 0);
      expect(await placesTaken(later), 1);
    });

    test('moving into a full slot is refused and changes nothing', () async {
      final later = slot.add(const Duration(days: 2));
      for (var i = 1; i <= 5; i++) {
        await repo.book(appt('f$i', 'x$i', when: later));
      }
      await repo.book(appt('a1', 'd1'));
      await expectLater(repo.reschedule('a1', later), throwsA(isA<SlotFull>()));
      expect(await placesTaken(slot), 1);
      expect(await placesTaken(later), 5);
    });
  });

  group('what the donor reads', () {
    test('the app says so in plain words', () async {
      final feed = AppointmentFeed(repo)..attach(_donor('d1'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      for (var i = 2; i <= 6; i++) {
        await repo.book(appt('o$i', 'x$i'));
      }
      final full = await feed.book(
        BookingRequest(
          centreId: 'pdn',
          type: DonationType.wholeBlood,
          at: slot,
        ),
      );
      expect(full, isNull);
      expect(feed.error, contains('full'));
    });

    test('a second booking is told to change the first', () async {
      final feed = AppointmentFeed(repo)..attach(_donor('d1'));
      final first = await feed.book(
        BookingRequest(
          centreId: 'pdn',
          type: DonationType.wholeBlood,
          at: slot,
        ),
      );
      expect(first, isNotNull);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final second = await feed.book(
        BookingRequest(
          centreId: 'pdn',
          type: DonationType.wholeBlood,
          at: slot.add(const Duration(days: 1)),
        ),
      );
      expect(second, isNull);
      expect(feed.error, contains('already have an appointment'));
    });
  });
}
