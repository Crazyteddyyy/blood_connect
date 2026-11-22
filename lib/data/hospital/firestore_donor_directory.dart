import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/appointments/appointment_model.dart';
import '../../features/hospital/donor_directory.dart';
import '../../features/hospital/hospital_models.dart';
import 'donor_directory_entry.dart';

/// Reads the `donorDirectory` collection. Donors' locations are not known
/// yet, so every distance is 0 and the pages leave distance out.
class FirestoreDonorDirectory implements DonorDirectory {
  FirestoreDonorDirectory({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  @override
  Stream<List<DonorCandidate>> watch() => _db
          .collection(DonorDirectoryEntry.collection)
          .where('isActive', isEqualTo: true)
          .snapshots()
          .map((snap) {
        final list = <DonorCandidate>[];
        for (final d in snap.docs) {
          final m = d.data();
          final type = m['bloodGroup'] as String? ?? '';
          if (type.isEmpty) continue;
          final last = m['lastDonation'];
          list.add(DonorCandidate(
            id: d.id,
            name: m['name'] as String? ?? '',
            bloodGroup: type,
            distanceKm: 0,
            lastDonation: last is Timestamp ? last.toDate() : null,
            lastDonationType: DonationType.values
                .where((t) => t.name == m['lastDonationType'])
                .firstOrNull,
            lat: (m['lat'] as num?)?.toDouble(),
            lng: (m['lng'] as num?)?.toDouble(),
          ));
        }
        return list;
      });
}
