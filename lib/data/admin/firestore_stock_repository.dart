import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/admin/stock_repository.dart';

/// Stock lives in one document, `bloodBank/stock`, as a map of blood type to
/// units: `units: {"A+": 24, "O-": 3, ...}`. An admin writes it; hospital
/// staff read it. The rules are in `firestore.rules`.
class FirestoreStockRepository implements StockRepository {
  FirestoreStockRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _db.collection('bloodBank').doc('stock');

  @override
  Stream<Map<String, int>> watch() => _doc.snapshots().map((snap) {
        final units = snap.data()?['units'];
        if (units is! Map) return <String, int>{};
        return {
          for (final e in units.entries)
            if (e.key is String && e.value is num)
              e.key as String: (e.value as num).toInt(),
        };
      });

  @override
  Future<void> adjust(String bloodGroup, int change) => _doc.set({
        'units': {bloodGroup: FieldValue.increment(change)},
      }, SetOptions(merge: true));

  @override
  Future<void> set(String bloodGroup, int units) => _doc.set({
        'units': {bloodGroup: units},
      }, SetOptions(merge: true));
}
