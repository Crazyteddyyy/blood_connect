import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/hospital/hospital_models.dart';
import '../../features/hospital/request_repository.dart';

/// Requests live in the Firestore collection `requests`. Each donor answer
/// is one document in `responses`, named `{requestId}_{donorId}`, so a donor
/// can answer a request only once. The rules are in `firestore.rules`.
class FirestoreRequestRepository implements RequestRepository {
  FirestoreRequestRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const requestsCollection = 'requests';
  static const responsesCollection = 'responses';

  /// Every field a new request has. The rules allow exactly these.
  static const requestFields = [
    'hospitalId',
    'hospitalName',
    'bloodGroup',
    'donorsNeeded',
    'urgency',
    'note',
    'postedAt',
    'alertedDonorIds',
    'bankAsked',
  ];

  /// Every field of a donor answer. The rules allow exactly these.
  static const responseFields = [
    'requestId',
    'hospitalId',
    'donorId',
    'donorName',
    'bloodGroup',
    'distanceKm',
    'respondedAt',
    'status',
  ];

  CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection(requestsCollection);
  CollectionReference<Map<String, dynamic>> get _responses =>
      _db.collection(responsesCollection);

  @override
  String newId() => _requests.doc().id;

  @override
  Stream<List<HospitalRequest>> watch({String? hospitalId}) {
    Query<Map<String, dynamic>> requests = _requests;
    Query<Map<String, dynamic>> responses = _responses;
    if (hospitalId != null) {
      requests = requests.where('hospitalId', isEqualTo: hospitalId);
      responses = responses.where('hospitalId', isEqualTo: hospitalId);
    }
    return _join(requests, responses);
  }

  @override
  Stream<List<HospitalRequest>> watchForDonor(String donorId) =>
      _join(_requests, _responses.where('donorId', isEqualTo: donorId));

  Stream<List<HospitalRequest>> _join(
    Query<Map<String, dynamic>> requests,
    Query<Map<String, dynamic>> responses,
  ) {
    late StreamController<List<HospitalRequest>> out;
    final subs = <StreamSubscription<Object?>>[];
    QuerySnapshot<Map<String, dynamic>>? lastRequests;
    QuerySnapshot<Map<String, dynamic>>? lastResponses;

    void emit() {
      final r = lastRequests;
      final a = lastResponses;
      if (r == null || a == null) return;
      out.add(_merge(r, a));
    }

    out = StreamController<List<HospitalRequest>>(
      onListen: () {
        subs.add(
          requests.snapshots().listen((s) {
            lastRequests = s;
            emit();
          }, onError: out.addError),
        );
        subs.add(
          responses.snapshots().listen((s) {
            lastResponses = s;
            emit();
          }, onError: out.addError),
        );
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  List<HospitalRequest> _merge(
    QuerySnapshot<Map<String, dynamic>> requests,
    QuerySnapshot<Map<String, dynamic>> responses,
  ) {
    final byRequest = <String, List<DonorResponse>>{};
    for (final d in responses.docs) {
      final m = d.data();
      final requestId = m['requestId'] as String?;
      if (requestId == null) continue;
      (byRequest[requestId] ??= []).add(
        DonorResponse(
          donorId: m['donorId'] as String? ?? '',
          donorName: m['donorName'] as String? ?? '',
          bloodGroup: m['bloodGroup'] as String? ?? '',
          distanceKm: (m['distanceKm'] as num?)?.toDouble() ?? 0,
          respondedAt: _time(m['respondedAt']) ?? DateTime.now(),
          status: _statusOf(m['status'] as String?),
        ),
      );
    }
    return [
      for (final d in requests.docs)
        HospitalRequest(
          id: d.id,
          hospitalId: d.data()['hospitalId'] as String? ?? '',
          hospitalName: d.data()['hospitalName'] as String? ?? '',
          bloodGroup: d.data()['bloodGroup'] as String? ?? '',
          donorsNeeded: (d.data()['donorsNeeded'] as num?)?.toInt() ?? 1,
          urgency: Urgency.values.firstWhere(
            (u) => u.name == d.data()['urgency'],
            orElse: () => Urgency.today,
          ),
          note: d.data()['note'] as String? ?? '',
          postedAt: _time(d.data()['postedAt']) ?? DateTime.now(),
          closedAt: _time(d.data()['closedAt']),
          filledAt: _time(d.data()['filledAt']),
          alertedDonorIds: ((d.data()['alertedDonorIds'] as List?) ?? const [])
              .whereType<String>()
              .toSet(),
          bankAsked: d.data()['bankAsked'] as bool? ?? false,
          bankUnitsOffered: (d.data()['bankUnitsOffered'] as num?)?.toInt(),
          responses: (byRequest[d.id] ?? [])
            ..sort((a, b) => a.respondedAt.compareTo(b.respondedAt)),
        ),
    ];
  }

  static DateTime? _time(Object? v) => v is Timestamp ? v.toDate() : null;

  static ResponseStatus _statusOf(String? name) => ResponseStatus.values
      .firstWhere((s) => s.name == name, orElse: () => ResponseStatus.onTheWay);

  @override
  Future<void> post(HospitalRequest r) => _requests.doc(r.id).set({
    'hospitalId': r.hospitalId,
    'hospitalName': r.hospitalName,
    'bloodGroup': r.bloodGroup,
    'donorsNeeded': r.donorsNeeded,
    'urgency': r.urgency.name,
    'note': r.note,
    'postedAt': Timestamp.fromDate(r.postedAt),
    'alertedDonorIds': r.alertedDonorIds.toList(),
    'bankAsked': r.bankAsked,
  });

  @override
  Future<void> close(HospitalRequest r, DateTime at) async {
    // hospitalId in the query lets the rules prove staff may read them all.
    final onTheWay = await _responses
        .where('hospitalId', isEqualTo: r.hospitalId)
        .where('requestId', isEqualTo: r.id)
        .where('status', isEqualTo: ResponseStatus.onTheWay.name)
        .get();
    final batch = _db.batch()
      ..update(_requests.doc(r.id), {'closedAt': Timestamp.fromDate(at)});
    for (final d in onTheWay.docs) {
      batch.update(d.reference, {'status': ResponseStatus.cancelled.name});
    }
    await batch.commit();
  }

  @override
  Future<void> setFilled(String requestId, DateTime at) =>
      _requests.doc(requestId).update({'filledAt': Timestamp.fromDate(at)});

  @override
  Future<void> setAlerted(String requestId, Set<String> donorIds) =>
      _requests.doc(requestId).update({'alertedDonorIds': donorIds.toList()});

  @override
  Future<void> setBank(String requestId, {required int offered}) => _requests
      .doc(requestId)
      .update({'bankAsked': true, 'bankUnitsOffered': offered});

  @override
  Future<void> addResponse(HospitalRequest r, DonorResponse x) =>
      _responses.doc('${r.id}_${x.donorId}').set({
        'requestId': r.id,
        'hospitalId': r.hospitalId,
        'donorId': x.donorId,
        'donorName': x.donorName,
        'bloodGroup': x.bloodGroup,
        'distanceKm': x.distanceKm,
        'respondedAt': Timestamp.fromDate(x.respondedAt),
        'status': x.status.name,
      });

  @override
  Future<void> setResponseStatus(
    String requestId,
    String donorId,
    ResponseStatus status,
  ) => _responses.doc('${requestId}_$donorId').update({'status': status.name});
}
