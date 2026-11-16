import 'dart:async';

import 'package:flutter/foundation.dart';

import '../auth/user_model.dart';
import '../hospital/blood_compatibility.dart';
import '../hospital/hospital_models.dart';
import '../hospital/request_repository.dart';

/// What the signed-in donor sees on the Emergency tab: the newest open
/// request their blood can help, and their own answer to it.
///
/// Donors see their own answers only, so counts of other donors are not
/// known here.
class EmergencyFeed extends ChangeNotifier {
  EmergencyFeed(this._repo, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final RequestRepository _repo;
  final DateTime Function() _now;

  StreamSubscription<List<HospitalRequest>>? _sub;
  UserModel? _donor;
  List<HospitalRequest> _all = [];
  bool _loaded = false;
  String? _error;

  /// The donor this feed follows, or null.
  UserModel? get donor => _donor;

  /// False until the first answer from the server.
  bool get loaded => _loaded;

  /// Set when something could not be loaded or saved.
  String? get error => _error;

  /// Follows who is logged in. Safe to call on every rebuild.
  void attach(UserModel? user) {
    final donor = (user != null && user.isDonor) ? user : null;
    if (donor?.id == _donor?.id) return;
    _sub?.cancel();
    _sub = null;
    _donor = donor;
    _all = [];
    _loaded = false;
    _error = null;
    if (donor == null) return;
    // No notify here: this runs while the app is building.
    _sub = _repo.watchForDonor(donor.id).listen(
      (list) {
        _all = list;
        _loaded = true;
        _error = null;
        notifyListeners();
      },
      onError: (Object _) {
        _loaded = true;
        _error = 'Could not load emergency requests.';
        notifyListeners();
      },
    );
  }

  /// The newest request still open that this donor's blood can help.
  HospitalRequest? get current {
    final donor = _donor;
    if (donor == null) return null;
    final open = _all
        .where((r) => !r.isClosed)
        .where((r) => BloodCompatibility.canGive(donor.bloodGroup, r.bloodGroup))
        .toList()
      ..sort((a, b) => b.postedAt.compareTo(a.postedAt));
    return open.firstOrNull;
  }

  /// This donor's own answer to [request], or null.
  DonorResponse? myResponse(HospitalRequest request) {
    final id = _donor?.id;
    return request.responses.where((x) => x.donorId == id).firstOrNull;
  }

  /// "I Will Donate". False (with [error] set) if it could not be saved.
  Future<bool> donate(HospitalRequest request) async {
    final donor = _donor;
    if (donor == null) return false;
    try {
      await _repo.addResponse(
        request,
        DonorResponse(
          donorId: donor.id,
          donorName: donor.name,
          bloodGroup: donor.bloodGroup,
          distanceKm: 0, // TODO: real distance once the phone shares location
          respondedAt: _now(),
        ),
      );
      _error = null;
      return true;
    } catch (_) {
      _error = 'Could not save your answer. Please try again.';
      notifyListeners();
      return false;
    }
  }

  /// "I can't make it": pulls out after saying yes.
  Future<bool> cancel(HospitalRequest request) async {
    final donor = _donor;
    if (donor == null) return false;
    try {
      await _repo.setResponseStatus(
          request.id, donor.id, ResponseStatus.cancelled);
      _error = null;
      return true;
    } catch (_) {
      _error = 'Could not save your answer. Please try again.';
      notifyListeners();
      return false;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
