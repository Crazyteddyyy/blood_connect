import 'admin_models.dart';

/// What a donor has chosen: campaigns joined, and reminders set.
class CampaignChoices {
  final Set<String> joined;
  final Set<String> reminders;
  const CampaignChoices({this.joined = const {}, this.reminders = const {}});
}

/// Where campaigns, and the donors' joins, are kept.
///
/// With none given, the admin uses its pretend list and the phone uses the
/// fixed list (tests, offline). `FirestoreCampaignRepository` is the real one.
abstract class CampaignRepository {
  /// Every campaign now, and again each time one changes.
  Stream<List<AdminCampaign>> watch();

  /// How many donors joined each campaign (campaign id -> count).
  /// Only an admin may read all joins.
  Stream<Map<String, int>> watchJoinCounts();

  /// This donor's own joins and reminders.
  Stream<CampaignChoices> watchChoices(String donorId);

  /// A new id no other campaign has.
  String newId();

  Future<void> add(AdminCampaign campaign);

  Future<void> close(String id, DateTime at);

  /// Deletes a finished campaign, and the donors' joins and reminders for it.
  Future<void> remove(String id);

  /// Joins or leaves ([reminder] false), or sets or removes a reminder.
  Future<void> setChoice(
    String campaignId,
    String donorId, {
    required bool reminder,
    required bool on,
  });
}
