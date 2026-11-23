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
  Stream<List<AdminAppointment>> watchAll() =>
      _col.snapshots().map(_list);

  @override
  Stream<List<AdminAppointment>> watchForDonor(String donorId) =>
      _col.where('donorId', isEqualTo: donorId).snapshots().map(_list);

  static List<AdminAppointment> _list(
          QuerySnapshot<Map<String, dynamic>> snap) =>
      [
        for (final d in snap.docs)
          AdminAppointment(
            id: d.id,
            donorId: d.data()['donorId'] as String? ?? '',
            centreId: d.data()['centreId'] as String? ?? '',
            dateTime: (d.data()['dateTime'] as Timestamp?)?.toDate() ??
                DateTime(2000),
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

  @override
  Future<void> book(AdminAppointment a) => _col.doc(a.id).set({
        'donorId': a.donorId,
        'centreId': a.centreId,
        'dateTime': Timestamp.fromDate(a.dateTime),
        'type': a.type.name,
        'status': a.status.name,
        'healthChecked': a.healthChecked,
      });

  @override
  Future<void> reschedule(String id, DateTime to) =>
      _col.doc(id).update({'dateTime': Timestamp.fromDate(to)});

  @override
  Future<void> setStatus(String id, AppointmentOutcome status) =>
      _col.doc(id).update({'status': status.name});
}
