import 'dart:async';

import 'package:flutter/foundation.dart';

import '../admin/admin_models.dart';
import '../admin/campaign_repository.dart';
import '../auth/user_model.dart';
import 'campaign_model.dart';

/// The campaigns a donor sees on the phone, and their own joins and
/// reminders. The long-standing [CampaignModel.joined] and
/// [CampaignModel.reminders] notifiers are kept in step, so the buttons on
/// every screen keep working as they did.
class CampaignFeed extends ChangeNotifier {
  CampaignFeed(this._repo, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final CampaignRepository _repo;
  final DateTime Function() _now;

  StreamSubscription<Object?>? _campaignSub;
  StreamSubscription<CampaignChoices>? _choiceSub;
  String? _donorId;
  List<(AdminCampaign, CampaignModel)> _entries = [];
  bool _loaded = false;
  String? _error;

  bool get loaded => _loaded;
  String? get error => _error;

  /// Open and upcoming first, then closed. Newest first within each.
  /// A campaign that finished more than two days ago is left out. This is
  /// worked out each time it is read, so it also goes while the app is open.
  List<CampaignModel> get campaigns {
    final now = _now();
    return List.unmodifiable([
      for (final (admin, model) in _entries)
        if (!admin.isHiddenFromDonors(now)) model,
    ]);
  }

  /// Follows who is logged in. Safe to call on every rebuild.
  void attach(UserModel? user) {
    final donor = (user != null && user.isDonor) ? user.id : null;
    if (donor == _donorId) return;
    _campaignSub?.cancel();
    _choiceSub?.cancel();
    _campaignSub = _choiceSub = null;
    _donorId = donor;
    _entries = [];
    _loaded = false;
    _error = null;
    CampaignModel.joined.value = {};
    CampaignModel.reminders.value = {};
    if (donor == null) return;
    // No notify here: this runs while the app is building.
    _campaignSub = _repo.watch().listen(
      (list) {
        final now = _now();
        _entries = [for (final c in list) (c, CampaignModel.fromAdmin(c, now))]
          ..sort((a, b) {
            final ac = a.$2.status == CampaignStatus.closed ? 1 : 0;
            final bc = b.$2.status == CampaignStatus.closed ? 1 : 0;
            return ac != bc ? ac - bc : b.$2.id.compareTo(a.$2.id);
          });
        _loaded = true;
        _error = null;
        notifyListeners();
      },
      onError: (Object _) {
        _loaded = true;
        _error = 'Could not load the campaigns.';
        notifyListeners();
      },
    );
    _choiceSub = _repo.watchChoices(donor).listen((c) {
      CampaignModel.joined.value = c.joined;
      CampaignModel.reminders.value = c.reminders;
    }, onError: (Object _) {});
  }

  /// Join or leave (open campaign), or set or remove a reminder (upcoming).
  /// Shows the change at once and puts it back if saving fails.
  Future<bool> toggle(CampaignModel campaign) async {
    final donor = _donorId;
    if (donor == null) return false;
    final reminder = campaign.status == CampaignStatus.upcoming;
    final notifier = reminder ? CampaignModel.reminders : CampaignModel.joined;
    final before = notifier.value;
    final on = !before.contains(campaign.id);
    CampaignModel.toggle(notifier, campaign.id);
    try {
      await _repo.setChoice(campaign.id, donor, reminder: reminder, on: on);
      _error = null;
      return true;
    } catch (_) {
      notifier.value = before;
      _error = 'Could not save. Please try again.';
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _campaignSub?.cancel();
    _choiceSub?.cancel();
    super.dispose();
  }
}
