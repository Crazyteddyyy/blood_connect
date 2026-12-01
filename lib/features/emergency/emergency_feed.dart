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
    _seen.clear();
    _known = {};
    _focusId = null;
    if (donor == null) return;
    // No notify here: this runs while the app is building.
    _sub = _repo
        .watchForDonor(donor.id)
        .listen(
          (list) {
            final firstTime = !_loaded;
            _all = list;
            _loaded = true;
            _error = null;
            final nowOpen = _open;
            final fresh = [
              for (final r in nowOpen)
                if (!_known.contains(r.id)) r,
            ];
            _known = {...nowOpen.map((r) => r.id)};
            if (_viewing) _seen.addAll(_known);
            notifyListeners();
            // The first answer is what was already there: no alert for it.
            if (!firstTime && fresh.isNotEmpty && !_viewing) {
              onNewRequest?.call(fresh.first);
            }
          },
          onError: (Object _) {
            _loaded = true;
            _error = 'Could not load emergency requests.';
            notifyListeners();
          },
        );
  }

  /// Requests this donor's blood can help, newest first. A request drops out
  /// when it is closed, when its time window has passed, or when enough donors
  /// gave blood (unless this donor is on the way, and still needs to see it).
  List<HospitalRequest> get _open {
    final donor = _donor;
    if (donor == null) return const [];
    final now = _now();
    bool answering(HospitalRequest r) => r.responses.any(
      (x) =>
          x.donorId == donor.id &&
          (x.status == ResponseStatus.onTheWay ||
              x.status == ResponseStatus.arrived),
    );
    return _all
        .where((r) => !r.isClosed)
        .where((r) => !r.isExpired(now))
        .where((r) => r.filledAt == null || answering(r))
        .where(
          (r) => BloodCompatibility.canGive(donor.bloodGroup, r.bloodGroup),
        )
        .toList()
      ..sort((a, b) => b.postedAt.compareTo(a.postedAt));
  }

  /// Every alert for this donor: open requests their blood can help,
  /// newest first.
  List<HospitalRequest> get alerts => _open;

  String? _focusId;

  /// The request the Emergency tab shows: the one picked from the alerts
  /// list if it is still open, otherwise the newest.
  HospitalRequest? get current {
    final open = _open;
    return open.where((r) => r.id == _focusId).firstOrNull ?? open.firstOrNull;
  }

  /// Makes the Emergency tab show this request (picked from the alerts).
  void focus(String requestId) {
    if (_focusId == requestId) return;
    _focusId = requestId;
    notifyListeners();
  }

  /// True when the donor has not looked at this request yet.
  bool isUnseen(HospitalRequest r) =>
      !_seen.contains(r.id) && myResponse(r) == null;

  /// Opening the alerts list counts as seeing every alert in it.
  void markAllSeen() => _markSeen();

  // -- The alert bell ----------------------------------------------------

  final Set<String> _seen = {};
  Set<String> _known = {};
  bool _viewing = false;

  /// Called when a request this donor can help arrives while the app is open
  /// (not for the ones already there when it started).
  void Function(HospitalRequest request)? onNewRequest;

  /// Open requests the donor has not looked at and has not answered.
  int get unseenCount => _open.where(isUnseen).length;

  /// True while the Emergency tab is on screen. New requests are then seen
  /// at once, so no bell shows for what the donor is looking at.
  void setViewing(bool viewing) {
    _viewing = viewing;
    if (viewing) _markSeen();
  }

  void _markSeen() {
    final before = unseenCount;
    _seen.addAll(_open.map((r) => r.id));
    if (unseenCount != before) notifyListeners();
  }

  /// This donor's own answer to [request], or null.
  DonorResponse? myResponse(HospitalRequest request) {
    final id = _donor?.id;
    return request.responses.where((x) => x.donorId == id).firstOrNull;
  }

  /// "I Will Donate". False (with [error] set) if it could not be saved.
  Future<bool> donate(HospitalRequest request, {double distanceKm = 0}) async {
    final donor = _donor;
    if (donor == null) return false;
    try {
      await _repo.addResponse(
        request,
        DonorResponse(
          donorId: donor.id,
          donorName: donor.name,
          bloodGroup: donor.bloodGroup,
          distanceKm: distanceKm, // 0 when the donor shares no location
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

  /// "Cancel My Response": the donor withdraws after saying yes.
  Future<bool> cancel(HospitalRequest request) async {
    final donor = _donor;
    if (donor == null) return false;
    try {
      await _repo.setResponseStatus(
        request.id,
        donor.id,
        ResponseStatus.cancelled,
      );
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
