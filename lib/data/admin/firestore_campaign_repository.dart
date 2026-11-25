import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/admin/admin_models.dart';
import '../../features/admin/campaign_repository.dart';

/// Campaigns live in `campaigns`. A donor's join or reminder is one document
/// in `campaignJoins`, named `{campaignId}_{donorId}_{joined|reminder}`.
/// The rules are in `firestore.rules`.
class FirestoreCampaignRepository implements CampaignRepository {
  FirestoreCampaignRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const campaignFields = [
    'title',
    'location',
    'description',
    'startDate',
    'endDate',
    'bloodGroups',
  ];

  /// Also written when the campaign has a cover photo.
  static const photoField = 'coverPhoto';

  static const joinFields = ['campaignId', 'donorId', 'kind'];

  CollectionReference<Map<String, dynamic>> get _campaigns =>
      _db.collection('campaigns');
  CollectionReference<Map<String, dynamic>> get _joins =>
      _db.collection('campaignJoins');

  @override
  String newId() => _campaigns.doc().id;

  static DateTime? _time(Object? v) => v is Timestamp ? v.toDate() : null;

  @override
  Stream<List<AdminCampaign>> watch() => _campaigns.snapshots().map(
        (snap) => [
          for (final d in snap.docs)
            AdminCampaign(
              id: d.id,
              title: d.data()['title'] as String? ?? '',
              location: d.data()['location'] as String? ?? '',
              description: d.data()['description'] as String? ?? '',
              startDate: _time(d.data()['startDate']) ?? DateTime(2000),
              endDate: _time(d.data()['endDate']) ?? DateTime(2000),
              bloodGroups: ((d.data()['bloodGroups'] as List?) ?? const [])
                  .whereType<String>()
                  .toList(),
              closedAt: _time(d.data()['closedAt']),
              coverPhoto: d.data()['coverPhoto'] as String?,
            ),
        ],
      );

  @override
  Stream<Map<String, int>> watchJoinCounts() =>
      _joins.where('kind', isEqualTo: 'joined').snapshots().map((snap) {
        final counts = <String, int>{};
        for (final d in snap.docs) {
          final id = d.data()['campaignId'] as String?;
          if (id != null) counts[id] = (counts[id] ?? 0) + 1;
        }
        return counts;
      });

  @override
  Stream<CampaignChoices> watchChoices(String donorId) =>
      _joins.where('donorId', isEqualTo: donorId).snapshots().map((snap) {
        final joined = <String>{};
        final reminders = <String>{};
        for (final d in snap.docs) {
          final id = d.data()['campaignId'] as String?;
          if (id == null) continue;
          (d.data()['kind'] == 'reminder' ? reminders : joined).add(id);
        }
        return CampaignChoices(joined: joined, reminders: reminders);
      });

  @override
  Future<void> add(AdminCampaign c) => _campaigns.doc(c.id).set({
        'title': c.title,
        'location': c.location,
        'description': c.description,
        'startDate': Timestamp.fromDate(c.startDate),
        'endDate': Timestamp.fromDate(c.endDate),
        'bloodGroups': c.bloodGroups,
        if (c.coverPhoto != null) photoField: c.coverPhoto,
      });

  @override
  Future<void> close(String id, DateTime at) =>
      _campaigns.doc(id).update({'closedAt': Timestamp.fromDate(at)});

  @override
  Future<void> remove(String id) async {
    // The joins go in the same batch, so none are left pointing nowhere.
    final joins = await _joins.where('campaignId', isEqualTo: id).get();
    final batch = _db.batch();
    for (final d in joins.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_campaigns.doc(id));
    await batch.commit();
  }

  @override
  Future<void> setChoice(
    String campaignId,
    String donorId, {
    required bool reminder,
    required bool on,
  }) {
    final kind = reminder ? 'reminder' : 'joined';
    final doc = _joins.doc('${campaignId}_${donorId}_$kind');
    return on
        ? doc.set({'campaignId': campaignId, 'donorId': donorId, 'kind': kind})
        : doc.delete();
  }
}
