import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/profile/location_sharing.dart';
import 'donor_directory_entry.dart';

/// The shared area lives in the donor's own public record,
/// `donorDirectory/{uid}`, as `lat`, `lng` and `locationAt`. Hospital staff
/// can read it there; only the donor can change it (see `firestore.rules`).
class FirestoreDonorLocationRepository implements DonorLocationRepository {
  FirestoreDonorLocationRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String id) =>
      _db.collection(DonorDirectoryEntry.collection).doc(id);

  @override
  Future<bool> isSharing(String donorId) async {
    final m = (await _doc(donorId).get()).data();
    return m != null && m['lat'] is num && m['lng'] is num;
  }

  @override
  Future<void> save(String donorId, double lat, double lng) =>
      _doc(donorId).update({
        'lat': lat,
        'lng': lng,
        'locationAt': Timestamp.now(),
      });

  @override
  Future<void> clear(String donorId) => _doc(donorId).update({
        'lat': FieldValue.delete(),
        'lng': FieldValue.delete(),
        'locationAt': FieldValue.delete(),
      });
}
