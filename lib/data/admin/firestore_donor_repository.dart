import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/admin/admin_models.dart';
import '../../features/admin/donor_repository.dart';
import '../../features/appointments/appointment_model.dart';
import '../auth/firebase_auth_backend.dart';
import '../hospital/donor_directory_entry.dart';

/// Donors are the documents in `users` whose role is "donor". Only an admin
/// can read all of them or change them (see `firestore.rules`).
class FirestoreDonorRepository implements DonorRepository {
  FirestoreDonorRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection(FirebaseAuthBackend.usersCollection);

  @override
  Stream<List<DonorRecord>> watch() =>
      _users.where('role', isEqualTo: 'donor').snapshots().map(
            (snap) => [for (final d in snap.docs) _record(d.id, d.data())],
          );

  static DonorRecord _record(String id, Map<String, dynamic> m) {
    final last = m['lastDonation'];
    final type = m['lastDonationType'] as String?;
    return DonorRecord(
      id: id,
      name: m['name'] as String? ?? '',
      email: m['email'] as String? ?? '',
      bloodGroup: m['bloodGroup'] as String? ?? '',
      dateOfBirth: DateTime.tryParse(m['dateOfBirth'] as String? ?? '') ??
          DateTime(2000),
      icNumber: m['icNumber'] as String? ?? '',
      phone: m['phone'] as String? ?? '',
      donationCount: (m['donationCount'] as num?)?.toInt() ?? 0,
      lastDonation: last is Timestamp ? last.toDate() : null,
      lastDonationType: DonationType.values
          .where((t) => t.name == type)
          .firstOrNull,
      isActive: m['isActive'] as bool? ?? true,
    );
  }

  /// Keeps the hospitals' public record of this donor in step with their
  /// profile (it is made here too, for donors who have none yet).
  Future<void> _syncDirectory(String donorId) async {
    final user = (await _users.doc(donorId).get()).data();
    if (user == null) return;
    await _db
        .collection(DonorDirectoryEntry.collection)
        .doc(donorId)
        .set(DonorDirectoryEntry.forAdmin(user), SetOptions(merge: true));
  }

  @override
  Future<void> setActive(String donorId, bool active) async {
    await _users.doc(donorId).update({'isActive': active});
    await _syncDirectory(donorId);
  }

  @override
  Future<void> remove(String donorId) async {
    // Profile, public record and joins go together, or not at all.
    final joins = await _db
        .collection('campaignJoins')
        .where('donorId', isEqualTo: donorId)
        .get();
    final batch = _db.batch()
      ..delete(_users.doc(donorId))
      ..delete(_db.collection(DonorDirectoryEntry.collection).doc(donorId));
    for (final j in joins.docs) {
      batch.delete(j.reference);
    }
    await batch.commit();
  }

  @override
  Future<void> recordDonation(
    String donorId, {
    required DateTime at,
    required DonationType type,
    String? appointmentId,
  }) async {
    // One transaction: the booking turns completed and the count goes up by
    // one, or neither happens. A booking already completed adds nothing, so a
    // second admin cannot count the same donation twice.
    await _db.runTransaction((tx) async {
      if (appointmentId != null) {
        final ref = _db.collection('appointments').doc(appointmentId);
        final a = await tx.get(ref);
        if (a.data()?['status'] == 'completed') return;
        // The donor may book again: free their booking lock.
        final lockRef = _db.collection('bookingLocks').doc(donorId);
        final lock = await tx.get(lockRef);
        tx.update(ref, {'status': 'completed'});
        if (lock.data()?['appointmentId'] == appointmentId) {
          tx.delete(lockRef);
        }
      }
      tx.update(_users.doc(donorId), {
        'donationCount': FieldValue.increment(1),
        'lastDonation': Timestamp.fromDate(at),
        'lastDonationType': type.name,
      });
    });
    await _syncDirectory(donorId);
  }
}
