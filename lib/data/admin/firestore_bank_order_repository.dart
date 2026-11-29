import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/admin/bank_order_repository.dart';
import '../../features/hospital/hospital_models.dart';

/// Orders live in the Firestore collection `bankOrders`. A hospital makes
/// them; an admin answers them (and the stock changes with the answer).
/// The rules are in `firestore.rules`.
class FirestoreBankOrderRepository implements BankOrderRepository {
  FirestoreBankOrderRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Every field of a new ask. The rules allow exactly these.
  static const fields = [
    'hospitalId',
    'hospitalName',
    'bloodGroup',
    'unitsAsked',
    'status',
    'askedAt',
  ];

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('bankOrders');

  @override
  String newId() => _col.doc().id;

  @override
  Stream<List<BankOrder>> watch({String? hospitalId}) {
    final Query<Map<String, dynamic>> q = hospitalId == null
        ? _col
        : _col.where('hospitalId', isEqualTo: hospitalId);
    return q.snapshots().map(
      (snap) => [
        for (final d in snap.docs)
          BankOrder(
            id: d.id,
            bloodGroup: d.data()['bloodGroup'] as String? ?? '',
            unitsAsked: (d.data()['unitsAsked'] as num?)?.toInt() ?? 0,
            unitsOffered: (d.data()['unitsOffered'] as num?)?.toInt() ?? 0,
            askedAt:
                (d.data()['askedAt'] as Timestamp?)?.toDate() ?? DateTime(2000),
            hospitalId: d.data()['hospitalId'] as String? ?? '',
            hospitalName: d.data()['hospitalName'] as String? ?? '',
            status: BankOrderStatus.values.firstWhere(
              (s) => s.name == d.data()['status'],
              orElse: () => BankOrderStatus.waiting,
            ),
          ),
      ]..sort((a, b) => a.askedAt.compareTo(b.askedAt)),
    );
  }

  @override
  Future<void> add(BankOrder o) => _col.doc(o.id).set({
    'hospitalId': o.hospitalId,
    'hospitalName': o.hospitalName,
    'bloodGroup': o.bloodGroup,
    'unitsAsked': o.unitsAsked,
    'status': BankOrderStatus.waiting.name,
    'askedAt': Timestamp.fromDate(o.askedAt),
  });

  @override
  Future<void> send(BankOrder o, {required int sent, required int newStock}) {
    final stockRef = _db.collection('bloodBank').doc('stock');
    // One transaction reads the ask and the stock again, so two admins
    // answering at once cannot both send, and the stock cannot go below zero.
    return _db.runTransaction((tx) async {
      final order = await tx.get(_col.doc(o.id));
      if (order.data()?['status'] != BankOrderStatus.waiting.name) {
        throw const OrderConflict('That ask was already answered.');
      }
      final stock = await tx.get(stockRef);
      final units = stock.data()?['units'];
      final have = units is Map
          ? (units[o.bloodGroup] as num?)?.toInt() ?? 0
          : 0;
      if (sent > have) {
        throw OrderConflict('Only $have ${o.bloodGroup} in stock now.');
      }
      tx.update(_col.doc(o.id), {
        'status': BankOrderStatus.sent.name,
        'unitsOffered': sent,
        'answeredAt': Timestamp.now(),
      });
      // The stock document exists here: have is at least sent, which is 1+.
      tx.update(stockRef, {
        'units.${o.bloodGroup}': have - sent,
      });
    });
  }

  @override
  Future<void> decline(BankOrder o) => _col.doc(o.id).update({
    'status': BankOrderStatus.declined.name,
    'unitsOffered': 0,
    'answeredAt': Timestamp.now(),
  });
}
