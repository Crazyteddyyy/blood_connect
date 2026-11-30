import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/admin/admin_models.dart';
import '../../features/appointments/appointment_model.dart';
import '../../features/appointments/appointment_repository.dart';

/// Appointments live in the Firestore collection `appointments`. A donor
/// books and changes their own; an admin sees all and records the result.
/// The rules are in `firestore.rules`.
class FirestoreAppointmentRepository implements AppointmentRepository {
  FirestoreAppointmentRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Every field of a new booking. The rules allow exactly these.
  static const fields = [
    'donorId',
    'centreId',
    'dateTime',
    'type',
    'status',
    'healthChecked',
  ];

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('appointments');

  @override
  String newId() => _col.doc().id;

  @override
  Stream<List<AdminAppointment>> watchAll() => _col.snapshots().map(_list);

  @override
  Stream<List<AdminAppointment>> watchForDonor(String donorId) =>
      _col.where('donorId', isEqualTo: donorId).snapshots().map(_list);

  static List<AdminAppointment> _list(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) => [
    for (final d in snap.docs)
      AdminAppointment(
        id: d.id,
        donorId: d.data()['donorId'] as String? ?? '',
        centreId: d.data()['centreId'] as String? ?? '',
        dateTime:
            (d.data()['dateTime'] as Timestamp?)?.toDate() ?? DateTime(2000),
        type: DonationType.values.firstWhere(
          (t) => t.name == d.data()['type'],
          orElse: () => DonationType.wholeBlood,
        ),
        status: AppointmentOutcome.values.firstWhere(
          (s) => s.name == d.data()['status'],
          orElse: () => AppointmentOutcome.confirmed,
        ),
        healthChecked: d.data()['healthChecked'] as bool? ?? false,
      ),
  ];

  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('appointmentSlots');

  CollectionReference<Map<String, dynamic>> get _locks =>
      _db.collection('bookingLocks');

  @override
  Stream<Map<int, int>> watchSlots(String centreId, DateTime day) {
    // Slot ids are "centre_milliseconds", so one day is a range of ids.
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final from = AppointmentSlots.idFor(centreId, start);
    final to = AppointmentSlots.idFor(centreId, end);
    return _slots
        .where(FieldPath.documentId, isGreaterThanOrEqualTo: from)
        .where(FieldPath.documentId, isLessThan: to)
        .snapshots()
        .map((snap) {
          final counts = <int, int>{};
          for (final d in snap.docs) {
            final ms = int.tryParse(d.id.split('_').last);
            if (ms != null) {
              counts[ms] = (d.data()['count'] as num?)?.toInt() ?? 0;
            }
          }
          return counts;
        });
  }

  static int _count(DocumentSnapshot<Map<String, dynamic>> s) =>
      (s.data()?['count'] as num?)?.toInt() ?? 0;

  @override
  Future<void> book(AdminAppointment a) => _db.runTransaction((tx) async {
    final lockRef = _locks.doc(a.donorId);
    final slotRef = _slots.doc(AppointmentSlots.idFor(a.centreId, a.dateTime));
    final lock = await tx.get(lockRef);
    final slot = await tx.get(slotRef);

    // One booking at a time: the last one must be over, cancelled or done.
    final oldId = lock.data()?['appointmentId'] as String?;
    if (oldId != null) {
      final old = (await tx.get(_col.doc(oldId))).data();
      final when = old?['dateTime'];
      if (old != null &&
          old['status'] == 'confirmed' &&
          when is Timestamp &&
          when.toDate().isAfter(DateTime.now())) {
        throw const AlreadyBooked();
      }
    }
    final count = _count(slot);
    if (count >= AppointmentSlots.capacity) throw const SlotFull();

    tx.set(_col.doc(a.id), {
      'donorId': a.donorId,
      'centreId': a.centreId,
      'dateTime': Timestamp.fromDate(a.dateTime),
      'type': a.type.name,
      'status': a.status.name,
      'healthChecked': a.healthChecked,
    });
    tx.set(lockRef, {'appointmentId': a.id});
    tx.set(slotRef, {'count': count + 1});
  });

  @override
  Future<void> reschedule(String id, DateTime to) =>
      _db.runTransaction((tx) async {
        final apptRef = _col.doc(id);
        final appt = (await tx.get(apptRef)).data();
        if (appt == null) {
          throw StateError('No such appointment');
        }
        final centreId = appt['centreId'] as String? ?? '';
        final donorId = appt['donorId'] as String? ?? '';
        final from = (appt['dateTime'] as Timestamp).toDate();
        final lock = await tx.get(_locks.doc(donorId));
        // Only a booking that holds a place (it has the lock) moves places.
        final holdsPlace = lock.data()?['appointmentId'] == id;
        final oldSlotId = AppointmentSlots.idFor(centreId, from);
        final newSlotId = AppointmentSlots.idFor(centreId, to);

        if (!holdsPlace || oldSlotId == newSlotId) {
          tx.update(apptRef, {'dateTime': Timestamp.fromDate(to)});
          return;
        }
        final oldSlot = await tx.get(_slots.doc(oldSlotId));
        final newSlot = await tx.get(_slots.doc(newSlotId));
        final newCount = _count(newSlot);
        if (newCount >= AppointmentSlots.capacity) throw const SlotFull();

        tx.update(apptRef, {'dateTime': Timestamp.fromDate(to)});
        if (_count(oldSlot) > 0) {
          tx.update(_slots.doc(oldSlotId), {'count': _count(oldSlot) - 1});
        }
        tx.set(_slots.doc(newSlotId), {'count': newCount + 1});
      });

  @override
  Future<void> setStatus(String id, AppointmentOutcome status) =>
      _db.runTransaction((tx) async {
        final apptRef = _col.doc(id);
        final appt = (await tx.get(apptRef)).data();
        if (appt == null) {
          throw StateError('No such appointment');
        }
        final donorId = appt['donorId'] as String? ?? '';
        final lockRef = _locks.doc(donorId);
        final lock = await tx.get(lockRef);
        final holdsPlace = lock.data()?['appointmentId'] == id;
        final slotId = AppointmentSlots.idFor(
          appt['centreId'] as String? ?? '',
          (appt['dateTime'] as Timestamp).toDate(),
        );
        final slot = await tx.get(_slots.doc(slotId));
        final wasConfirmed = appt['status'] == 'confirmed';

        tx.update(apptRef, {'status': status.name});
        if (!holdsPlace || status == AppointmentOutcome.confirmed) return;
        // The booking is not ahead any more: the donor may book again.
        tx.delete(lockRef);
        // A cancelled booking gives its place back. A done one keeps it.
        if (status == AppointmentOutcome.cancelled &&
            wasConfirmed &&
            _count(slot) > 0) {
          tx.update(_slots.doc(slotId), {'count': _count(slot) - 1});
        }
      });
}
