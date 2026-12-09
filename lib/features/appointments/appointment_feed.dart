import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../admin/admin_models.dart';
import '../auth/user_model.dart';
import '../history/donation_record_model.dart';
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
    _sub = _repo
        .watchForDonor(donor.id)
        .listen(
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

  /// Volume of one donation, by type, for the History page.
  static const _volumeMl = {
    DonationType.wholeBlood: 450,
    DonationType.platelets: 250,
    DonationType.plasma: 600,
  };

  /// The volume shown for one donation of [type], so every screen agrees.
  static int volumeFor(DonationType type) => _volumeMl[type]!;

  /// Donations that happened (completed appointments), newest first. Feeds
  /// History, the rest-period countdown and the profile numbers.
  List<DonationRecord> get donations => [
    for (final a in _all)
      if (a.status == AppointmentOutcome.completed)
        DonationRecord(
          id: a.id,
          centreName: CentreModel.byId(a.centreId)?.name ?? a.centreId,
          centreAddress: CentreModel.byId(a.centreId)?.address ?? '',
          dateTime: a.dateTime,
          donationType: a.type,
          volumeMl: _volumeMl[a.type]!,
          bloodGroup: _donor?.bloodGroup ?? '',
        ),
  ]..sort((a, b) => b.dateTime.compareTo(a.dateTime));

  /// How full each time is on [day] at [centreId]. See
  /// [AppointmentRepository.watchSlots].
  Stream<Map<int, int>> slotCounts(String centreId, DateTime day) =>
      _repo.watchSlots(centreId, day);

  /// Books a slot. Returns the new appointment, or null (with [error] set).
  Future<AppointmentModel?> book(BookingRequest r) async {
    final donor = _donor;
    if (donor == null) return null;
    if (!r.at.isAfter(_now())) {
      _error = 'Pick a time in the future.';
      notifyListeners();
      return null;
    }
    // One booking at a time. The server checks this again for certain.
    if (upcoming.any((m) => m.dateTime.isAfter(_now()))) {
      _error = _haveBooking;
      notifyListeners();
      return null;
    }
    final a = AdminAppointment(
      id: _repo.newId(),
      donorId: donor.id,
      centreId: r.centreId,
      dateTime: r.at,
      type: r.type,
      healthChecked: r.healthChecked,
    );
    try {
      await _repo.book(a);
      _error = null;
      return _model(a);
    } on AlreadyBooked {
      _error = _haveBooking;
      notifyListeners();
      return null;
    } on SlotFull {
      _error = _slotFull;
      notifyListeners();
      return null;
    } catch (e) {
      _error = 'Could not book${_code(e)}. Please try again.';
      notifyListeners();
      return null;
    }
  }

  static const _haveBooking =
      'You already have an appointment coming up. '
      'Change or cancel it first, then book a new one.';
  static const _slotFull =
      'That time is full. Please pick another time or day.';

  /// ' (permission-denied)' for a Firebase error, so a failure can be told apart.
  static String _code(Object e) => e is FirebaseException ? ' (${e.code})' : '';

  Future<bool> reschedule(String id, DateTime to) =>
      _change(() => _repo.reschedule(id, to));

  Future<bool> cancel(String id) =>
      _change(() => _repo.setStatus(id, AppointmentOutcome.cancelled));

  Future<bool> _change(Future<void> Function() write) async {
    try {
      await write();
      _error = null;
      return true;
    } on SlotFull {
      _error = _slotFull;
      notifyListeners();
      return false;
    } catch (e) {
      _error =
          'Could not save the change${_code(e)}. It may be too close to '
          'the appointment. Please try again.';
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
AppointmentFeed? appointmentFeedOf(
  BuildContext context, {
  bool listen = false,
}) {
  try {
    return Provider.of<AppointmentFeed>(context, listen: listen);
  } on ProviderNotFoundException {
    return null;
  }
}

/// The donor's donations: real ones when the feed exists, otherwise
/// [fallback] (the fixed list while working offline). Pass listen: false
/// from a button handler.
List<DonationRecord> donationsOf(
  BuildContext context, {
  List<DonationRecord>? fallback,
  bool listen = true,
}) =>
    appointmentFeedOf(context, listen: listen)?.donations ??
    fallback ??
    DonationRecord.mock;
