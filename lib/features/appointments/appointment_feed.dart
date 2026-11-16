import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../admin/admin_models.dart';
import '../auth/user_model.dart';
import '../map/centre_model.dart';
import 'appointment_model.dart';
import 'appointment_repository.dart';

/// The signed-in donor's own appointments, and booking, rescheduling and
/// cancelling them. The screens ask this when it exists, and use the fixed
/// list when it does not (tests, offline work).
class AppointmentFeed extends ChangeNotifier {
  AppointmentFeed(this._repo, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final AppointmentRepository _repo;
  final DateTime Function() _now;

  StreamSubscription<List<AdminAppointment>>? _sub;
  UserModel? _donor;
  List<AdminAppointment> _all = [];
  bool _loaded = false;
  String? _error;

  bool get loaded => _loaded;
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
        _error = 'Could not load your appointments.';
        notifyListeners();
      },
    );
  }

  AppointmentModel _model(AdminAppointment a) {
    final centre = CentreModel.byId(a.centreId);
    return AppointmentModel(
      id: a.id,
      centreId: a.centreId,
      centreName: centre?.name ?? a.centreId,
      centreAddress: centre?.address ?? '',
      dateTime: a.dateTime,
      donationType: a.type,
      status: switch (a.status) {
        AppointmentOutcome.confirmed => AppointmentStatus.confirmed,
        AppointmentOutcome.completed => AppointmentStatus.completed,
        _ => AppointmentStatus.cancelled,
      },
      bloodGroup: _donor?.bloodGroup ?? '',
    );
  }

  /// Booked and still to come, soonest first.
  List<AppointmentModel> get upcoming => [
        for (final a in _all)
          if (a.status == AppointmentOutcome.confirmed) _model(a),
      ]..sort((a, b) => a.dateTime.compareTo(b.dateTime));

  /// Donations that happened, newest first.
  List<AppointmentModel> get past => [
        for (final a in _all)
          if (a.status == AppointmentOutcome.completed) _model(a),
      ]..sort((a, b) => b.dateTime.compareTo(a.dateTime));

  /// Books a slot. Returns the new appointment, or null (with [error] set).
  Future<AppointmentModel?> book(BookingRequest r) async {
    final donor = _donor;
    if (donor == null) return null;
    if (!r.at.isAfter(_now())) {
      _error = 'Pick a time in the future.';
      notifyListeners();
      return null;
    }
    final a = AdminAppointment(
      id: _repo.newId(),
      donorId: donor.id,
      centreId: r.centreId,
      dateTime: r.at,
      type: r.type,
    );
    try {
      await _repo.book(a);
      _error = null;
      return _model(a);
    } catch (_) {
      _error = 'Could not book. Please try again.';
      notifyListeners();
      return null;
    }
  }

  Future<bool> reschedule(String id, DateTime to) =>
      _change(() => _repo.reschedule(id, to));

  Future<bool> cancel(String id) =>
      _change(() => _repo.setStatus(id, AppointmentOutcome.cancelled));

  Future<bool> _change(Future<void> Function() write) async {
    try {
      await write();
      _error = null;
      return true;
    } catch (_) {
      _error = 'Could not save the change. It may be too close to the '
          'appointment. Please try again.';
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

/// The live feed, or null when there is none (tests, offline work).
AppointmentFeed? appointmentFeedOf(BuildContext context,
    {bool listen = false}) {
  try {
    return Provider.of<AppointmentFeed>(context, listen: listen);
  } on ProviderNotFoundException {
    return null;
  }
}
