import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../core/services/location_service.dart';
import '../auth/user_model.dart';

/// Where a donor's shared area is kept. With none given, sharing is off and
/// the switch on the Profile page is just a local switch (tests, offline).
abstract class DonorLocationRepository {
  /// True when this donor already shares an area.
  Future<bool> isSharing(String donorId);

  /// Saves the area. [lat] and [lng] are already rounded.
  Future<void> save(String donorId, double lat, double lng);

  /// Stops sharing: the saved area is removed.
  Future<void> clear(String donorId);
}

/// How a donor shares where they are with hospitals, and what the app can
/// work out from it (distance to a hospital).
///
/// Sharing is opt-in and off until the donor switches it on. Hospitals only
/// ever get the area rounded to 2 decimals (about 1 km), never the exact
/// spot. The exact position stays on the phone and is used only to show
/// distance on the donor's own screens.
class LocationSharing extends ChangeNotifier {
  LocationSharing(
    this._repo, {
    LocationService service = const LocationService(),
  }) : _locator = service;

  final DonorLocationRepository _repo;
  final LocationService _locator;

  String? _donorId;
  bool _enabled = false;
  bool _busy = false;
  double? _lat;
  double? _lng;
  LocationAccess? _problem;

  bool get enabled => _enabled;
  bool get busy => _busy;

  /// Why sharing could not start (permission or GPS), or null.
  LocationAccess? get problem => _problem;

  /// The exact position now, or null. Never leaves the phone.
  ({double lat, double lng})? get position =>
      _lat == null ? null : (lat: _lat!, lng: _lng!);

  /// What hospitals get: about 1 km of room, not the exact spot.
  static double round(double degrees) => (degrees * 100).round() / 100;

  /// Follows who is logged in. Safe to call on every rebuild.
  void attach(UserModel? user) {
    final id = (user != null && user.isDonor) ? user.id : null;
    if (id == _donorId) return;
    _donorId = id;
    _enabled = false;
    _lat = _lng = null;
    _problem = null;
    if (id != null) _restore(id);
  }

  /// If the donor shared before, load that and refresh the position quietly.
  /// No permission prompt here: only the switch asks.
  Future<void> _restore(String id) async {
    try {
      if (!await _repo.isSharing(id) || _donorId != id) return;
      _enabled = true;
      notifyListeners();
      if (await _locator.check() == LocationAccess.granted) {
        await _update(id);
      }
    } catch (_) {
      // A failed refresh keeps the old area. Nothing to tell the donor.
    }
  }

  Future<void> _update(String id) async {
    final p = await _locator.currentPosition();
    if (_donorId != id) return;
    _lat = p.latitude;
    _lng = p.longitude;
    await _repo.save(id, round(p.latitude), round(p.longitude));
    notifyListeners();
  }

  /// The switch on the Profile page. Returns false if it could not turn on.
  Future<bool> setEnabled(bool on) async {
    final id = _donorId;
    if (id == null || _busy) return false;
    _busy = true;
    _problem = null;
    notifyListeners();
    try {
      if (!on) {
        await _repo.clear(id);
        _enabled = false;
        _lat = _lng = null;
        return true;
      }
      final access = await _locator.request();
      if (access != LocationAccess.granted) {
        _problem = access;
        _enabled = false;
        return false;
      }
      await _update(id);
      _enabled = true;
      return true;
    } catch (_) {
      _problem = LocationAccess.denied;
      _enabled = false;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Straight-line km from the donor to a place, one decimal. Null if the
  /// position is not known. At least 0.1, so "known" never reads as 0.
  double? distanceKmTo(double lat, double lng) {
    final here = position;
    if (here == null) return null;
    final km =
        LocationService.distanceMetres(here.lat, here.lng, lat, lng) / 1000;
    final r = (km * 10).round() / 10;
    return r < 0.1 ? 0.1 : r;
  }
}

/// The live sharing helper, or null when there is none (tests, offline).
LocationSharing? locationSharingOf(BuildContext context,
    {bool listen = true}) {
  try {
    return Provider.of<LocationSharing>(context, listen: listen);
  } on ProviderNotFoundException {
    return null;
  }
}
