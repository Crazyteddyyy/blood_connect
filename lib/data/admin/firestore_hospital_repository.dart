import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/admin/admin_models.dart';
import '../../features/admin/hospital_repository.dart';
import '../auth/firebase_auth_backend.dart';

/// Hospitals live in the Firestore collection `hospitals`, one document
/// each. Only an admin can read or change them (see `firestore.rules`).
class FirestoreHospitalRepository implements HospitalRepository {
  FirestoreHospitalRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const collection = 'hospitals';

  /// Every field of a hospital document. The rules allow exactly these.
  static const fields = ['name', 'email', 'staffCount', 'isActive'];

  CollectionReference<Map<String, dynamic>> get _hospitals =>
      _db.collection(collection);

  @override
  Stream<List<HospitalAccount>> watch() => _hospitals.snapshots().map(
    (snap) => [
      for (final d in snap.docs)
        HospitalAccount(
          id: d.id,
          name: d.data()['name'] as String? ?? '',
          email: d.data()['email'] as String? ?? '',
          staffCount: (d.data()['staffCount'] as num?)?.toInt() ?? 1,
          isActive: d.data()['isActive'] as bool? ?? true,
        ),
    ],
  );

  @override
  String newId() => _hospitals.doc().id;

  @override
  Future<void> add(HospitalAccount h) => _hospitals.doc(h.id).set({
    'name': h.name,
    'email': h.email,
    'staffCount': h.staffCount,
    'isActive': h.isActive,
  });

  @override
  Future<void> setActive(String id, bool active) async {
    // Staff logins follow the hospital: one batch, so all change or none.
    final staff = await _db
        .collection(FirebaseAuthBackend.usersCollection)
        .where('hospitalId', isEqualTo: id)
        .where('role', isEqualTo: 'healthcare')
        .get();
    final batch = _db.batch()..update(_hospitals.doc(id), {'isActive': active});
    for (final d in staff.docs) {
      batch.update(d.reference, {'isActive': active});
    }
    await batch.commit();
  }

  @override
  Future<void> remove(String id) async {
    // The hospital and its staff profiles go together, or not at all.
    final staff = await _db
        .collection(FirebaseAuthBackend.usersCollection)
        .where('hospitalId', isEqualTo: id)
        .where('role', isEqualTo: 'healthcare')
        .get();
    final batch = _db.batch()..delete(_hospitals.doc(id));
    for (final d in staff.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }
}
