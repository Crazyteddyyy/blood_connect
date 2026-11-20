import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../features/admin/admin_models.dart';
import '../../features/admin/audit_repository.dart';

/// The change record lives in the Firestore collection `auditLog`. Only an
/// admin can read or add to it, and nobody can edit or delete an entry
/// (see `firestore.rules`). Each entry carries the id of the admin who made
/// it, which the rules check against the logged-in account.
class FirestoreAuditRepository implements AuditRepository {
  FirestoreAuditRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _authOverride = auth;

  final FirebaseFirestore _db;
  final FirebaseAuth? _authOverride;

  /// How many of the newest entries to load.
  static const keep = 200;

  /// Every field of an entry. The rules allow exactly these.
  static const fields = ['message', 'by', 'byId', 'at', 'donorId'];

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('auditLog');

  @override
  String newId() => _col.doc().id;

  @override
  Stream<List<AuditEntry>> watch() => _col
      .orderBy('at', descending: true)
      .limit(keep)
      .snapshots()
      .map((snap) => [
            for (final d in snap.docs.reversed)
              AuditEntry(
                id: d.id,
                message: d.data()['message'] as String? ?? '',
                by: d.data()['by'] as String? ?? '',
                at: (d.data()['at'] as Timestamp?)?.toDate() ??
                    DateTime(2000),
                donorId: d.data()['donorId'] as String?,
              ),
          ]);

  @override
  Future<void> add(AuditEntry e) {
    final uid = (_authOverride ?? FirebaseAuth.instance).currentUser?.uid ?? '';
    return _col.doc(e.id).set({
      'message': e.message,
      'by': e.by,
      'byId': uid,
      'at': Timestamp.fromDate(e.at),
      if (e.donorId != null) 'donorId': e.donorId,
    });
  }
}
