import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/utils/validators.dart';
import '../appointments/appointment_model.dart';
import '../home/donor_progress.dart' show restDays, shortDate, timeLabel;
import '../hospital/blood_compatibility.dart';
import '../hospital/hospital_models.dart';
import '../map/centre_model.dart';
import 'admin_models.dart';
import '../appointments/appointment_repository.dart';
import 'audit_repository.dart';
import 'bank_order_repository.dart';
import 'campaign_repository.dart';
import 'donor_repository.dart';
import 'hospital_repository.dart';
import 'stock_repository.dart';
import '../hospital/request_repository.dart';

/// Everything the Blood Bank Admin can do.
///
/// Data comes from Firestore through repositories (donors, campaigns,
/// appointments, requests, hospitals, stock and stock asks). With none given
/// it uses pretend data in memory, which is how the tests and offline work
/// run. The Recent activity list is kept in memory for the session only.
class AdminProvider extends ChangeNotifier {
  AdminProvider({
    DateTime Function()? clock,
    List<DonorRecord>? donors,
    List<AdminCampaign>? campaigns,
    List<AdminAppointment>? appointments,
    List<HospitalRequest>? requests,
    List<HospitalAccount>? hospitals,
    HospitalRepository? hospitalRepository,
    RequestRepository? requestRepository,
    DonorRepository? donorRepository,
    CampaignRepository? campaignRepository,
    AppointmentRepository? appointmentRepository,
    StockRepository? stockRepository,
    BankOrderRepository? bankOrderRepository,
    AuditRepository? auditRepository,
  })  : _now = clock ?? DateTime.now,
        _hospitalRepo = hospitalRepository,
        _requestRepo = requestRepository,
        _donorRepo = donorRepository,
        _campaignRepo = campaignRepository,
        _appointmentRepo = appointmentRepository,
        _stockRepo = stockRepository,
        _orderRepo = bankOrderRepository,
        _auditRepo = auditRepository {
    _donors = donors ?? (_donorRepo == null ? _mockDonors(_now()) : []);
    _campaigns =
        campaigns ?? (_campaignRepo == null ? _mockCampaigns(_now()) : []);
    // The pretend appointments name pretend donors, so with real donors they
    // start empty until appointments are kept online too.
    _appointments = appointments ??
        (_donorRepo == null && _appointmentRepo == null
            ? _mockAppointments(_now())
            : []);
    _requests =
        requests ?? (_requestRepo == null ? _mockRequests(_now()) : []);
    _hospitals = hospitals ?? (_hospitalRepo == null ? _mockHospitals() : []);
  }

  final HospitalRepository? _hospitalRepo;
  final RequestRepository? _requestRepo;
  final DonorRepository? _donorRepo;
  final CampaignRepository? _campaignRepo;
  final AppointmentRepository? _appointmentRepo;
  final StockRepository? _stockRepo;
  final BankOrderRepository? _orderRepo;
  StreamSubscription<List<BankOrder>>? _orderSub;
  List<BankOrder> _orders = [];
  String? _orderError;

  /// Set when the hospitals' asks could not be loaded or saved.
  String? get orderError => _orderError;

  /// Newest first.
  List<BankOrder> get bankOrders => List.unmodifiable(_orders.reversed);

  /// Asks waiting for an answer, oldest first.
  List<BankOrder> get waitingOrders =>
      List.unmodifiable(_orders.where((o) => o.isWaiting));

  int stockOf(String bloodGroup) => _stock[bloodGroup] ?? 0;

  /// Sends [units] of what a hospital asked for, and takes them off the stock.
  /// Throws [StateError] if the ask was already answered or the stock is too
  /// low, and [ArgumentError] for a bad number.
  void sendOrder(String id, int units, {required String by}) {
    final o = _waiting(id);
    if (units < 1 || units > o.unitsAsked) {
      throw ArgumentError.value(
          units, 'units', 'Must be 1 to ${o.unitsAsked}');
    }
    final have = stockOf(o.bloodGroup);
    if (units > have) {
      throw StateError('Only $have ${o.bloodGroup} in stock.');
    }
    _stock = {..._stock, o.bloodGroup: have - units};
    _setOrder(BankOrder(
      id: o.id,
      bloodGroup: o.bloodGroup,
      unitsAsked: o.unitsAsked,
      unitsOffered: units,
      askedAt: o.askedAt,
      hospitalId: o.hospitalId,
      hospitalName: o.hospitalName,
      status: BankOrderStatus.sent,
    ));
    _saveOrder(_orderRepo?.send(o, sent: units, newStock: have - units));
    _log('Sent $units ${o.bloodGroup} to ${_orderHospital(o)}', by);
    notifyListeners();
  }

  /// Says no to a hospital's ask.
  void declineOrder(String id, {required String by}) {
    final o = _waiting(id);
    _setOrder(BankOrder(
      id: o.id,
      bloodGroup: o.bloodGroup,
      unitsAsked: o.unitsAsked,
      unitsOffered: 0,
      askedAt: o.askedAt,
      hospitalId: o.hospitalId,
      hospitalName: o.hospitalName,
      status: BankOrderStatus.declined,
    ));
    _saveOrder(_orderRepo?.decline(o));
    _log('Declined ${o.bloodGroup} ask from ${_orderHospital(o)}', by);
    notifyListeners();
  }

  String _orderHospital(BankOrder o) =>
      o.hospitalName.isNotEmpty ? o.hospitalName : sourceName(o.hospitalId);

  BankOrder _waiting(String id) {
    final o = _orders.where((x) => x.id == id).firstOrNull;
    if (o == null) throw ArgumentError.value(id, 'id', 'No such ask');
    if (!o.isWaiting) throw StateError('That ask was already answered.');
    return o;
  }

  void _setOrder(BankOrder o) {
    _orders = [for (final x in _orders) x.id == o.id ? o : x];
  }

  void _saveOrder(Future<void>? write) {
    write?.catchError((Object e) {
      _orderError = e is OrderConflict
          ? '${e.message} Nothing was changed.'
          : 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
  }

  void _connectOrders() {
    final repo = _orderRepo;
    if (repo == null) return;
    _orderSub?.cancel();
    _orderSub = repo.watch().listen(
      (list) {
        _orders = list;
        _orderError = null;
        notifyListeners();
      },
      onError: (Object _) {
        _orderError = 'Could not load the asks.';
        notifyListeners();
      },
    );
  }
  StreamSubscription<Map<String, int>>? _stockSub;
  String? _stockError;
  late Map<String, int> _stock =
      _stockRepo == null ? {...mockStock} : <String, int>{};

  /// The pretend stock used when none is kept online.
  static const mockStock = {
    'A+': 24, 'A-': 4, 'B+': 18, 'B-': 2,
    'AB+': 9, 'AB-': 1, 'O+': 6, 'O-': 3,
  };

  /// Most units one type can hold here. Stops a typing slip.
  static const maxStockUnits = 9999;

  /// Set when the stock could not be loaded or saved.
  String? get stockError => _stockError;

  /// Every blood type, A to O, with its units (0 if none recorded).
  List<BankStock> get stock => [
        for (final t in BloodCompatibility.types) BankStock(t, _stock[t] ?? 0),
      ];

  /// Adds [change] units to one type (negative takes away). The server does the
  /// adding, so two admins pressing at once both count. Throws [ArgumentError]
  /// for a bad type, or if the result would be below 0 or above the maximum.
  void adjustStock(String bloodGroup, int change, {required String by}) {
    final type = BloodCompatibility.normalize(bloodGroup);
    if (type == null) {
      throw ArgumentError.value(bloodGroup, 'bloodGroup', 'Not a blood type');
    }
    final before = _stock[type] ?? 0;
    final after = before + change;
    if (change == 0) return;
    if (after < 0 || after > maxStockUnits) {
      throw ArgumentError.value(
          after, 'units', 'Must be 0 to $maxStockUnits');
    }
    _stock = {..._stock, type: after};
    _stockRepo?.adjust(type, change).catchError((Object _) {
      _stockError = 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
    _log('Stock $type: $before to $after units', by);
    notifyListeners();
  }

  /// Sets one type's units. Throws [ArgumentError] for a bad type or number.
  void setStock(String bloodGroup, int units, {required String by}) {
    final type = BloodCompatibility.normalize(bloodGroup);
    if (type == null) {
      throw ArgumentError.value(bloodGroup, 'bloodGroup', 'Not a blood type');
    }
    if (units < 0 || units > maxStockUnits) {
      throw ArgumentError.value(
          units, 'units', 'Must be 0 to $maxStockUnits');
    }
    final before = _stock[type] ?? 0;
    if (before == units) return;
    _stock = {..._stock, type: units};
    _stockRepo?.set(type, units).catchError((Object _) {
      _stockError = 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
    _log('Stock $type: $before to $units units', by);
    notifyListeners();
  }
  StreamSubscription<List<AdminAppointment>>? _appointmentSub;
  String? _appointmentError;

  /// Set when the appointments could not be loaded or saved.
  String? get appointmentError => _appointmentError;
  StreamSubscription<List<AdminCampaign>>? _campaignSub;
  StreamSubscription<Map<String, int>>? _joinSub;
  List<AdminCampaign> _campaignDocs = [];
  Map<String, int> _joinCounts = {};
  String? _campaignError;

  /// Set when the campaigns could not be loaded or saved.
  String? get campaignError => _campaignError;
  StreamSubscription<List<DonorRecord>>? _donorSub;
  String? _donorError;

  /// Set when the donors could not be loaded or saved.
  String? get donorError => _donorError;
  StreamSubscription<List<HospitalRequest>>? _requestSub;
  StreamSubscription<List<HospitalAccount>>? _hospitalSub;
  String? _hospitalError;

  /// Starts reading the hospital list. Call it once an admin is logged in:
  /// before that, Firestore refuses. Safe to call again after a log-in.
  void connect() {
    _connectRequests();
    _connectDonors();
    _connectCampaigns();
    _connectAppointments();
    _connectStock();
    _connectOrders();
    _connectAudit();
    final repo = _hospitalRepo;
    if (repo == null) return;
    _hospitalSub?.cancel();
    _hospitalSub = repo.watch().listen(
      (list) {
        _hospitals = list;
        _hospitalError = null;
        notifyListeners();
      },
      onError: (Object _) {
        _hospitalError = 'Could not load the hospitals.';
        notifyListeners();
      },
    );
  }

  void _connectStock() {
    final repo = _stockRepo;
    if (repo == null) return;
    _stockSub?.cancel();
    _stockSub = repo.watch().listen(
      (units) {
        _stock = units;
        _stockError = null;
        notifyListeners();
      },
      onError: (Object _) {
        _stockError = 'Could not load the stock.';
        notifyListeners();
      },
    );
  }

  void _connectAppointments() {
    final repo = _appointmentRepo;
    if (repo == null) return;
    _appointmentSub?.cancel();
    _appointmentSub = repo.watchAll().listen(
      (list) {
        _appointments = list;
        _appointmentError = null;
        notifyListeners();
      },
      onError: (Object _) {
        _appointmentError = 'Could not load the appointments.';
        notifyListeners();
      },
    );
  }

  void _connectCampaigns() {
    final repo = _campaignRepo;
    if (repo == null) return;
    void rebuild() {
      _campaigns = [
        for (final c in _campaignDocs)
          c.copyWith(joinedCount: _joinCounts[c.id] ?? 0),
      ];
      _campaignError = null;
      notifyListeners();
    }

    void fail(Object _) {
      _campaignError = 'Could not load the campaigns.';
      notifyListeners();
    }

    _campaignSub?.cancel();
    _joinSub?.cancel();
    _campaignSub = repo.watch().listen((list) {
      _campaignDocs = list;
      rebuild();
    }, onError: fail);
    _joinSub = repo.watchJoinCounts().listen((counts) {
      _joinCounts = counts;
      rebuild();
    }, onError: fail);
  }

  void _saveCampaign(Future<void>? write) {
    write?.catchError((Object _) {
      _campaignError = 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
  }

  void _connectDonors() {
    final repo = _donorRepo;
    if (repo == null) return;
    _donorSub?.cancel();
    _donorSub = repo.watch().listen(
      (list) {
        _donors = list;
        _donorError = null;
        notifyListeners();
      },
      onError: (Object _) {
        _donorError = 'Could not load the donors.';
        notifyListeners();
      },
    );
  }

  void _saveDonor(Future<void>? write) {
    write?.catchError((Object _) {
      _donorError = 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
  }

  void _connectRequests() {
    final repo = _requestRepo;
    if (repo == null) return;
    _requestSub?.cancel();
    _requestSub = repo.watch().listen(
      (list) {
        _requests = list;
        _requestError = null;
        notifyListeners();
      },
      onError: (Object _) {
        _requestError = 'Could not load the requests.';
        notifyListeners();
      },
    );
  }

  String? _requestError;

  /// Set when the requests could not be loaded or saved.
  String? get requestError => _requestError;

  /// Set when the hospital list could not be loaded or saved.
  String? get hospitalError => _hospitalError;

  @override
  void dispose() {
    _hospitalSub?.cancel();
    _requestSub?.cancel();
    _donorSub?.cancel();
    _campaignSub?.cancel();
    _joinSub?.cancel();
    _appointmentSub?.cancel();
    _stockSub?.cancel();
    _orderSub?.cancel();
    _auditSub?.cancel();
    super.dispose();
  }

  final DateTime Function() _now;
  late List<DonorRecord> _donors;
  late List<AdminCampaign> _campaigns;
  late List<AdminAppointment> _appointments;
  late List<HospitalRequest> _requests;
  late List<HospitalAccount> _hospitals;
  final List<AuditEntry> _audit = [];
  final AuditRepository? _auditRepo;
  StreamSubscription<List<AuditEntry>>? _auditSub;
  String? _auditError;

  /// Set when the activity list could not be loaded or saved.
  String? get auditError => _auditError;

  void _connectAudit() {
    final repo = _auditRepo;
    if (repo == null) return;
    _auditSub?.cancel();
    _auditSub = repo.watch().listen(
      (list) {
        _audit
          ..clear()
          ..addAll(list);
        _auditError = null;
        notifyListeners();
      },
      onError: (Object _) {
        _auditError = 'Could not load the recent activity.';
        notifyListeners();
      },
    );
  }
  int _nextId = 1;

  /// The donor-side age rule: "Age is between 18 and 65".
  static const minAge = 18;
  static const maxAge = 65;

  // ── Reading ─────────────────────────────────────────────────────────────

  int get totalDonors => _donors.length;

  /// How many of ALL donors have this status (ignores any filter).
  int countWhere(DonorStatus status) =>
      _donors.where((d) => statusOf(d) == status).length;

  DonorRecord? donorById(String id) =>
      _donors.where((d) => d.id == id).firstOrNull;

  /// Filtered list, A to Z by name. Every filter is optional.
  List<DonorRecord> donors({
    String query = '',
    String? bloodGroup,
    DonorStatus? status,
  }) {
    final q = query.trim().toLowerCase();
    return _donors
        .where((d) => q.isEmpty || d.name.toLowerCase().contains(q))
        .where((d) => bloodGroup == null || d.bloodGroup == bloodGroup)
        .where((d) => status == null || statusOf(d) == status)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Whole years old today (birthday today counts).
  int ageOf(DonorRecord d) {
    final now = _now();
    var age = now.year - d.dateOfBirth.year;
    final hadBirthday = now.month > d.dateOfBirth.month ||
        (now.month == d.dateOfBirth.month && now.day >= d.dateOfBirth.day);
    if (!hadBirthday) age--;
    return age;
  }

  bool _ageOk(DonorRecord d) {
    final age = ageOf(d);
    return age >= minAge && age <= maxAge;
  }

  /// Days left before they can give again. 0 = ready (or never gave).
  int restDaysLeft(DonorRecord d) {
    final last = d.lastDonation;
    if (last == null) return 0;
    final rest = restDays[d.lastDonationType ?? DonationType.wholeBlood]!;
    final left = rest - _daysSince(last);
    return left < 0 ? 0 : left;
  }

  /// Whole days since the donor last gave, or null if never.
  int? daysSinceLastDonation(DonorRecord d) =>
      d.lastDonation == null ? null : _daysSince(d.lastDonation!);

  int _daysSince(DateTime when) {
    final now = _now();
    return DateTime(now.year, now.month, now.day)
        .difference(DateTime(when.year, when.month, when.day))
        .inDays;
  }

  DonorStatus statusOf(DonorRecord d) {
    if (!d.isActive) return DonorStatus.disabled;
    if (!_ageOk(d)) return DonorStatus.ageOut;
    if (restDaysLeft(d) > 0) return DonorStatus.resting;
    return DonorStatus.eligible;
  }

  /// The checklist behind "Verify eligibility".
  DonorEligibility verifyEligibility(String donorId) {
    final d = _get(donorId);
    final age = ageOf(d);
    final since = daysSinceLastDonation(d);
    final left = restDaysLeft(d);
    return DonorEligibility([
      EligibilityItem(
        'Age is between $minAge and $maxAge',
        _ageOk(d),
        '$age years old',
      ),
      EligibilityItem(
        'Rest period since last donation is over',
        left == 0,
        since == null
            ? 'Has not donated yet'
            : left == 0
                ? 'Last gave $since days ago'
                : 'Last gave $since days ago, $left more '
                    '${left == 1 ? 'day' : 'days'} to wait',
      ),
      EligibilityItem(
        'Account is active',
        d.isActive,
        d.isActive ? 'Active' : 'Disabled by an admin',
      ),
    ]);
  }

  /// Every change by an admin, newest first.
  List<AuditEntry> get recentActivity => List.unmodifiable(_audit.reversed);

  /// Newest first.
  List<AuditEntry> auditFor(String donorId) => List.unmodifiable(
      _audit.where((e) => e.donorId == donorId).toList().reversed);

  // ── Changing ────────────────────────────────────────────────────────────

  /// Turns a donor's account off or on. [by] is the admin's name, kept in
  /// the audit trail. Does nothing (and logs nothing) if already in that
  /// state.
  void setDonorActive(String donorId, bool active, {required String by}) {
    final d = _get(donorId);
    if (d.isActive == active) return;
    _donors = [
      for (final x in _donors) x.id == donorId ? x.copyWith(isActive: active) : x,
    ];
    _saveDonor(_donorRepo?.setActive(donorId, active));
    _log(active ? 'Account enabled' : 'Account disabled', by,
        donorId: donorId);
    notifyListeners();
  }

  /// Deletes a donor's profile, their public record and their campaign
  /// joins. Their bookings and answers stay as the blood bank's records,
  /// with no profile behind them. The donor's login (email and password) is
  /// held by Firebase Authentication, which the free plan lets only the donor
  /// remove. The same email can sign up again.
  void removeDonor(String donorId, {required String by}) {
    final d = _get(donorId);
    _saveDonor(_donorRepo?.remove(donorId));
    _donors = [
      for (final x in _donors)
        if (x.id != donorId) x,
    ];
    _log('Donor account deleted: ${d.name}', by);
    notifyListeners();
  }

  DonorRecord _get(String id) {
    final d = donorById(id);
    if (d == null) throw ArgumentError.value(id, 'donorId', 'No such donor');
    return d;
  }

  // ── Campaigns ───────────────────────────────────────────────────────────

  static const maxTitleLength = 80;
  static const maxPlaceLength = 80;
  static const maxDescriptionLength = 500;

  /// Today's date, without the time. The pages use it for "Today" labels
  /// and the earliest day a campaign can start.
  DateTime get today {
    final n = _now();
    return DateTime(n.year, n.month, n.day);
  }

  DateTime get _today => today;

  CampaignPhase phaseOf(AdminCampaign c) {
    if (c.closedAt != null) return CampaignPhase.closed;
    if (c.endDate.isBefore(_today)) return CampaignPhase.ended;
    if (c.startDate.isAfter(_today)) return CampaignPhase.upcoming;
    return CampaignPhase.active;
  }

  int countPhase(CampaignPhase phase) =>
      _campaigns.where((c) => phaseOf(c) == phase).length;

  int get totalCampaigns => _campaigns.length;

  AdminCampaign? campaignById(String id) =>
      _campaigns.where((c) => c.id == id).firstOrNull;

  /// Newest start date first.
  List<AdminCampaign> campaigns({CampaignPhase? phase}) => _campaigns
      .where((c) => phase == null || phaseOf(c) == phase)
      .toList()
    ..sort((a, b) => b.startDate.compareTo(a.startDate));

  /// The first thing wrong with a new campaign, in words, or null if fine.
  /// The form shows this under the fields.
  String? validateCampaign({
    required String title,
    required String location,
    required DateTime startDate,
    required DateTime endDate,
    String description = '',
    List<String> bloodGroups = const [],
    String? coverPhoto,
  }) {
    final t = title.trim();
    final l = location.trim();
    if (t.isEmpty) return 'Add a title.';
    if (t.length > maxTitleLength) {
      return 'The title is too long ($maxTitleLength letters at most).';
    }
    if (l.isEmpty) return 'Add a place.';
    if (l.length > maxPlaceLength) {
      return 'The place is too long ($maxPlaceLength letters at most).';
    }
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (start.isBefore(_today)) return 'The campaign cannot start in the past.';
    if (end.isBefore(start)) return 'The end date is before the start date.';
    if (description.trim().length > maxDescriptionLength) {
      return 'The description is too long ($maxDescriptionLength letters at most).';
    }
    for (final g in bloodGroups) {
      if (BloodCompatibility.normalize(g) == null) return 'Not a blood type: $g';
    }
    if (coverPhoto != null &&
        coverPhoto.length > AdminCampaign.maxCoverPhotoLength) {
      return 'The photo is too big. Pick a smaller one.';
    }
    return null;
  }

  /// Publishes a campaign. Throws [ArgumentError] if [validateCampaign]
  /// would have found a problem.
  AdminCampaign createCampaign({
    required String title,
    required String location,
    required DateTime startDate,
    required DateTime endDate,
    String description = '',
    List<String> bloodGroups = const [],
    String? coverPhoto,
    required String by,
  }) {
    final problem = validateCampaign(
      title: title,
      location: location,
      startDate: startDate,
      endDate: endDate,
      description: description,
      bloodGroups: bloodGroups,
      coverPhoto: coverPhoto,
    );
    if (problem != null) throw ArgumentError(problem);

    final types = {
      for (final g in bloodGroups) BloodCompatibility.normalize(g)!,
    }.toList()
      ..sort((a, b) => BloodCompatibility.types
          .indexOf(a)
          .compareTo(BloodCompatibility.types.indexOf(b)));
    final c = AdminCampaign(
      id: _campaignRepo?.newId() ?? 'camp-${_nextId++}',
      title: title.trim(),
      location: location.trim(),
      description: description.trim(),
      startDate: DateTime(startDate.year, startDate.month, startDate.day),
      endDate: DateTime(endDate.year, endDate.month, endDate.day),
      bloodGroups: types,
      coverPhoto: coverPhoto,
    );
    _campaigns = [..._campaigns, c];
    _saveCampaign(_campaignRepo?.add(c));
    _log('Campaign "${c.title}" published', by);
    notifyListeners();
    return c;
  }

  /// Stops a campaign that has not finished. Donors can no longer join.
  void closeCampaign(String id, {required String by}) {
    final c = campaignById(id);
    if (c == null) throw ArgumentError.value(id, 'id', 'No such campaign');
    final phase = phaseOf(c);
    if (phase == CampaignPhase.closed || phase == CampaignPhase.ended) {
      throw StateError('"${c.title}" is already ${phase.label.toLowerCase()}.');
    }
    final at = _now();
    _saveCampaign(_campaignRepo?.close(id, at));
    _campaigns = [
      for (final x in _campaigns) x.id == id ? x.copyWith(closedAt: at) : x,
    ];
    _log('Campaign "${c.title}" closed', by);
    notifyListeners();
  }

  /// Deletes a campaign that is over or closed, with the donors' joins for
  /// it. A running or upcoming one must be closed first.
  void removeCampaign(String id, {required String by}) {
    final c = campaignById(id);
    if (c == null) throw ArgumentError.value(id, 'id', 'No such campaign');
    final phase = phaseOf(c);
    if (phase != CampaignPhase.closed && phase != CampaignPhase.ended) {
      throw StateError('Close "${c.title}" first. Only a finished '
          'campaign can be removed.');
    }
    _saveCampaign(_campaignRepo?.remove(id));
    _campaigns = [
      for (final x in _campaigns)
        if (x.id != id) x,
    ];
    _log('Campaign "${c.title}" removed', by);
    notifyListeners();
  }

  // ── Appointments ────────────────────────────────────────────────────────

  int get totalAppointments => _appointments.length;

  AdminAppointment? appointmentById(String id) =>
      _appointments.where((a) => a.id == id).firstOrNull;

  int countAppointments(AppointmentOutcome status) =>
      _appointments.where((a) => a.status == status).length;

  /// Soonest first.
  List<AdminAppointment> appointments({
    String? centreId,
    AppointmentOutcome? status,
  }) =>
      _appointments
          .where((a) => centreId == null || a.centreId == centreId)
          .where((a) => status == null || a.status == status)
          .toList()
        ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

  /// Centres that have at least one appointment, for the filter.
  List<String> get appointmentCentreIds =>
      {for (final a in _appointments) a.centreId}.toList();

  /// Today or earlier. Completed and no-show can only be set for these.
  bool hasStarted(AdminAppointment a) {
    final day = DateTime(a.dateTime.year, a.dateTime.month, a.dateTime.day);
    return !day.isAfter(_today);
  }

  /// A heads-up about the donor for a confirmed booking, or null if all
  /// is well. The admin can still go ahead.
  String? appointmentWarning(String id) {
    final a = _getAppointment(id);
    if (a.status != AppointmentOutcome.confirmed) return null;
    // A booking whose donor is gone must not break the page that lists it.
    final d = donorById(a.donorId);
    if (d == null) return 'Donor record not found.';
    if (!d.isActive) return 'Account is disabled.';
    // Age on the day of the booking.
    var age = a.dateTime.year - d.dateOfBirth.year;
    final hadBirthday = a.dateTime.month > d.dateOfBirth.month ||
        (a.dateTime.month == d.dateOfBirth.month &&
            a.dateTime.day >= d.dateOfBirth.day);
    if (!hadBirthday) age--;
    if (age < minAge || age > maxAge) {
      return 'Outside the age range ($minAge to $maxAge).';
    }
    final last = d.lastDonation;
    if (last != null) {
      final rest = restDays[d.lastDonationType ?? DonationType.wholeBlood]!;
      final readyOn = DateTime(last.year, last.month, last.day + rest);
      final onDay = DateTime(a.dateTime.year, a.dateTime.month, a.dateTime.day);
      if (onDay.isBefore(readyOn)) {
        return 'Still resting on that day. Ready on ${shortDate(readyOn)}.';
      }
    }
    return null;
  }

  /// The donor came and gave blood. Updates the donor's record: last
  /// donation, how many times, and so the rest period starts.
  void completeAppointment(String id, {required String by}) {
    final a = _getChangeable(id, needsStarted: true);
    final d = _get(a.donorId);
    final now = _now();
    final when = a.dateTime.isAfter(now) ? now : a.dateTime;
    _saveDonor(_donorRepo?.recordDonation(
      d.id,
      at: when,
      type: a.type,
      appointmentId: a.id,
    ));
    _donors = [
      for (final x in _donors)
        x.id == d.id
            ? x.copyWith(
                donationCount: x.donationCount + 1,
                lastDonation: when,
                lastDonationType: a.type,
              )
            : x,
    ];
    _setAppointment(a.copyWith(status: AppointmentOutcome.completed));
    _log('Donation recorded: ${a.type.label} at ${_centreName(a.centreId)}',
        by, donorId: d.id);
    notifyListeners();
  }

  /// The donor did not come.
  void markNoShow(String id, {required String by}) {
    final a = _getChangeable(id, needsStarted: true);
    _setAppointment(a.copyWith(status: AppointmentOutcome.noShow));
    _log('Marked as no-show (${timeLabel(a.dateTime)} at '
        '${_centreName(a.centreId)})', by, donorId: a.donorId);
    notifyListeners();
  }

  /// Cancels a booking, on any day.
  void cancelAppointment(String id, {required String by}) {
    final a = _getChangeable(id, needsStarted: false);
    _setAppointment(a.copyWith(status: AppointmentOutcome.cancelled));
    _log('Appointment cancelled by admin (${shortDate(a.dateTime)} at '
        '${_centreName(a.centreId)})', by, donorId: a.donorId);
    notifyListeners();
  }

  String _centreName(String centreId) =>
      CentreModel.byId(centreId)?.name ?? centreId;

  AdminAppointment _getAppointment(String id) {
    final a = appointmentById(id);
    if (a == null) throw ArgumentError.value(id, 'id', 'No such appointment');
    return a;
  }

  AdminAppointment _getChangeable(String id, {required bool needsStarted}) {
    final a = _getAppointment(id);
    if (a.status != AppointmentOutcome.confirmed) {
      throw StateError('Only a confirmed appointment can be changed '
          '(this one is ${a.status.label.toLowerCase()}).');
    }
    if (needsStarted && !hasStarted(a)) {
      throw StateError('That appointment is on a later day.');
    }
    return a;
  }

  void _setAppointment(AdminAppointment a) {
    _appointmentRepo?.setStatus(a.id, a.status).catchError((Object _) {
      _appointmentError = 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
    _appointments = [for (final x in _appointments) x.id == a.id ? a : x];
  }

  void _log(String message, String by, {String? donorId}) {
    final entry = AuditEntry(
      id: _auditRepo?.newId() ?? 'aud-${_nextId++}',
      message: message,
      by: by,
      at: _now(),
      donorId: donorId,
    );
    _audit.add(entry);
    _auditRepo?.add(entry).catchError((Object _) {
      _auditError = 'Could not save this change to the activity list.';
      notifyListeners();
    });
  }
  // ── Emergency requests ──────────────────────────────────────────────────

  /// The blood bank can post a request itself. Its id is its centre id.
  static const bloodBankId = 'pdn';
  static const maxDonorsPerRequest = 20;
  static const maxNoteLength = 300;

  int get totalRequests => _requests.length;

  int countRequests(RequestStatus status) =>
      _requests.where((r) => r.status == status).length;

  /// Open or partly filled: still asking for donors.
  int get activeRequestCount => _requests.where((r) => r.isActive).length;

  HospitalRequest? requestById(String id) =>
      _requests.where((r) => r.id == id).firstOrNull;

  /// Newest first.
  List<HospitalRequest> requests({RequestStatus? status, String? sourceId}) =>
      _requests
          .where((r) => status == null || r.status == status)
          .where((r) => sourceId == null || r.hospitalId == sourceId)
          .toList()
        ..sort((a, b) => b.postedAt.compareTo(a.postedAt));

  /// Who posted a request: a hospital's name, or the blood bank.
  String sourceName(String sourceId) {
    if (sourceId == bloodBankId) return 'Blood bank (direct)';
    return hospitalById(sourceId)?.name ?? sourceId;
  }

  /// Eligible donors who can safely give to [patientType]. Shown before
  /// publishing. (The admin side has no distances, so no distance limit.)
  int reachCount(String patientType) => _reach(patientType).length;

  List<DonorRecord> _reach(String patientType) => _donors
      .where((d) => statusOf(d) == DonorStatus.eligible)
      .where((d) => BloodCompatibility.canGive(d.bloodGroup, patientType))
      .toList();

  /// The first thing wrong with a request, in words, or null if fine.
  String? validateRequest({
    required String? sourceId,
    required String? bloodGroup,
    required int donorsNeeded,
    String note = '',
  }) {
    if (sourceId == null) return 'Pick who the request is from.';
    final fromBank = sourceId == bloodBankId;
    final hospital = hospitalById(sourceId);
    if (!fromBank && (hospital == null || !hospital.isActive)) {
      return 'That hospital account is not active.';
    }
    if (BloodCompatibility.normalize(bloodGroup) == null) {
      return 'Pick the blood type first.';
    }
    if (donorsNeeded < 1 || donorsNeeded > maxDonorsPerRequest) {
      return 'Donors needed must be 1 to $maxDonorsPerRequest.';
    }
    if (note.trim().length > maxNoteLength) {
      return 'The note is too long ($maxNoteLength letters at most).';
    }
    return null;
  }

  /// Posts an emergency request for the blood bank or a hospital.
  /// Every eligible donor who can give is alerted. Throws [ArgumentError]
  /// if [validateRequest] would have found a problem.
  HospitalRequest publishRequest({
    required String sourceId,
    required String bloodGroup,
    required int donorsNeeded,
    required Urgency urgency,
    String note = '',
    required String by,
  }) {
    final problem = validateRequest(
      sourceId: sourceId,
      bloodGroup: bloodGroup,
      donorsNeeded: donorsNeeded,
      note: note,
    );
    if (problem != null) throw ArgumentError(problem);
    final type = BloodCompatibility.normalize(bloodGroup)!;
    final r = HospitalRequest(
      id: _requestRepo?.newId() ?? 'req-${_nextId++}',
      hospitalId: sourceId,
      hospitalName: CentreModel.byId(sourceId)?.name ?? sourceName(sourceId),
      bloodGroup: type,
      donorsNeeded: donorsNeeded,
      urgency: urgency,
      note: note.trim(),
      postedAt: _now(),
      alertedDonorIds: _reach(type).map((d) => d.id).toSet(),
    );
    _requests = [..._requests, r];
    _saveRequest(_requestRepo?.post(r));
    _log('Emergency request published: $type from ${sourceName(sourceId)}', by);
    notifyListeners();
    return r;
  }

  /// Stops a request that is still asking. Donors on the way are told
  /// to stop.
  void closeRequest(String id, {required String by}) {
    final r = requestById(id);
    if (r == null) throw ArgumentError.value(id, 'id', 'No such request');
    if (r.isClosed) throw StateError('This request is already closed.');
    if (!r.isActive) throw StateError('This request is already fulfilled.');
    final at = _now();
    _saveRequest(_requestRepo?.close(r, at));
    _requests = [
      for (final x in _requests)
        x.id == id
            ? x.copyWith(closedAt: at, responses: [
                for (final y in x.responses)
                  y.status == ResponseStatus.onTheWay
                      ? y.copyWith(status: ResponseStatus.cancelled)
                      : y,
              ])
            : x,
    ];
    _log('Emergency request closed: ${r.bloodGroup} from '
        '${sourceName(r.hospitalId)}', by);
    notifyListeners();
  }

  // ── Hospital accounts ───────────────────────────────────────────────────

  static const maxHospitalNameLength = 80;

  /// A to Z.
  List<HospitalAccount> get hospitals => List.unmodifiable(
      [..._hospitals]..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())));

  HospitalAccount? hospitalById(String id) =>
      _hospitals.where((h) => h.id == id).firstOrNull;

  int get activeHospitalCount => _hospitals.where((h) => h.isActive).length;

  /// Requests from this hospital that are still asking for donors.
  int openRequestsOf(String hospitalId) =>
      _requests.where((r) => r.hospitalId == hospitalId && r.isActive).length;

  String? validateHospital({required String name, required String email}) {
    final n = name.trim();
    if (n.isEmpty) return 'Add the hospital name.';
    if (n.length > maxHospitalNameLength) {
      return 'The name is too long ($maxHospitalNameLength letters at most).';
    }
    final emailProblem = Validators.email(email);
    if (emailProblem != null) return emailProblem;
    final e = email.trim().toLowerCase();
    if (_hospitals.any((h) => h.email.toLowerCase() == e)) {
      return 'That email already has an account.';
    }
    if (_hospitals.any((h) => h.name.toLowerCase() == n.toLowerCase())) {
      return 'A hospital with that name already has an account.';
    }
    return null;
  }

  /// An id for a hospital about to be made. The staff login stores it, so it
  /// must be picked before [createHospital] and passed in.
  String newHospitalId() => _hospitalRepo?.newId() ?? 'hosp-${_nextId++}';

  /// Creates a hospital account. Throws [ArgumentError] if
  /// [validateHospital] would have found a problem.
  /// The staff login is made before this (see [StaffAccountCreator]).
  HospitalAccount createHospital({
    required String name,
    required String email,
    required String by,
    String? id,
  }) {
    final problem = validateHospital(name: name, email: email);
    if (problem != null) throw ArgumentError(problem);
    final h = HospitalAccount(
      id: id ?? newHospitalId(),
      name: name.trim(),
      email: email.trim().toLowerCase(),
    );
    _hospitals = [..._hospitals, h];
    _save(_hospitalRepo?.add(h));
    _log('Hospital account created: ${h.name}', by);
    notifyListeners();
    return h;
  }

  /// Switches a hospital's login off or on. Does nothing (and logs nothing)
  /// if already in that state. Its open requests stay open until closed.
  void setHospitalActive(String id, bool active, {required String by}) {
    final h = hospitalById(id);
    if (h == null) throw ArgumentError.value(id, 'id', 'No such hospital');
    if (h.isActive == active) return;
    _hospitals = [
      for (final x in _hospitals) x.id == id ? x.copyWith(isActive: active) : x,
    ];
    _save(_hospitalRepo?.setActive(id, active));
    _log(active ? 'Hospital enabled: ${h.name}' : 'Hospital disabled: ${h.name}',
        by);
    notifyListeners();
  }

  /// Deletes a hospital and its staff profiles. Only a disabled hospital
  /// can be deleted, so a working one is never removed by a slip. Its past
  /// requests stay, with the hospital's name on them.
  void removeHospital(String id, {required String by}) {
    final h = hospitalById(id);
    if (h == null) throw ArgumentError.value(id, 'id', 'No such hospital');
    if (h.isActive) {
      throw StateError('Disable ${h.name} first. Only a disabled hospital '
          'can be deleted.');
    }
    _save(_hospitalRepo?.remove(id));
    _hospitals = [
      for (final x in _hospitals)
        if (x.id != id) x,
    ];
    _log('Hospital deleted: ${h.name}', by);
    notifyListeners();
  }

  void _saveRequest(Future<void>? write) {
    write?.catchError((Object _) {
      _requestError = 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
  }

  /// Saves in the background. If it fails, the next snapshot puts the old
  /// list back and this says why.
  void _save(Future<void>? write) {
    write?.catchError((Object _) {
      _hospitalError = 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
  }

  // ── Report charts ───────────────────────────────────────────────────────

  /// How many donors there are of each blood type, in the usual order.
  Map<String, int> get donorsByBloodType => {
        for (final t in BloodCompatibility.types)
          t: _donors.where((d) => d.bloodGroup == t).length,
      };

  /// Completed donations in each of the last [months] months, oldest first.
  /// The key is the first day of the month.
  Map<DateTime, int> donationsByMonth({int months = 6}) {
    final now = _now();
    final result = <DateTime, int>{
      for (var i = months - 1; i >= 0; i--) DateTime(now.year, now.month - i): 0,
    };
    for (final a in _appointments) {
      if (a.status != AppointmentOutcome.completed) continue;
      final key = DateTime(a.dateTime.year, a.dateTime.month);
      if (result.containsKey(key)) result[key] = result[key]! + 1;
    }
    return result;
  }

  // ── Reports ─────────────────────────────────────────────────────────────

  /// Counts everything from the data held right now. There is no history
  /// yet, so there are no monthly charts. They come with the database.
  AdminReport buildReport() {
    String pct(int part, int whole) =>
        whole == 0 ? 'n/a' : '${(part * 100 / whole).round()}%';
    final donorTotal = _donors.length;

    return AdminReport(_now(), [
      // Donors
      ReportRow('Donors', 'Registered donors', '$donorTotal'),
      for (final s in DonorStatus.values.reversed)
        ReportRow('Donors', s.label, '${countWhere(s)}'),
      // Donors by blood type (with bars)
      for (final t in BloodCompatibility.types)
        ReportRow(
          'Donors by blood type',
          t,
          '${_donors.where((d) => d.bloodGroup == t).length}',
          share: donorTotal == 0
              ? 0
              : _donors.where((d) => d.bloodGroup == t).length / donorTotal,
        ),
      // Emergency requests
      ReportRow('Emergency requests', 'Total requests', '$totalRequests'),
      for (final s in RequestStatus.values)
        ReportRow('Emergency requests', s.label, '${countRequests(s)}'),
      ReportRow(
        'Emergency requests',
        'Fulfilled, of those finished',
        pct(countRequests(RequestStatus.fulfilled),
            countRequests(RequestStatus.fulfilled) +
                countRequests(RequestStatus.closed)),
      ),
      // Appointments
      ReportRow('Appointments', 'Total appointments', '$totalAppointments'),
      for (final s in AppointmentOutcome.values)
        ReportRow('Appointments', s.label, '${countAppointments(s)}'),
      ReportRow(
        'Appointments',
        'No-show rate, of those that took place',
        pct(countAppointments(AppointmentOutcome.noShow),
            countAppointments(AppointmentOutcome.noShow) +
                countAppointments(AppointmentOutcome.completed)),
      ),
      // Campaigns
      ReportRow('Campaigns', 'Total campaigns', '$totalCampaigns'),
      for (final p in CampaignPhase.values.reversed)
        ReportRow('Campaigns', p.label, '${countPhase(p)}'),
      ReportRow('Campaigns', 'People joined',
          '${_campaigns.fold<int>(0, (sum, c) => sum + c.joinedCount)}'),
    ]);
  }
  // ── Dashboard ───────────────────────────────────────────────────────────

  /// Confirmed bookings that have not happened yet.
  List<AdminAppointment> get upcomingAppointments {
    final now = _now();
    return appointments(status: AppointmentOutcome.confirmed)
        .where((a) => !a.dateTime.isBefore(now))
        .toList();
  }

  /// Confirmed bookings whose time has passed. Someone should mark them
  /// Completed or No-show.
  List<AdminAppointment> get appointmentsToMark {
    final now = _now();
    return appointments(status: AppointmentOutcome.confirmed)
        .where((a) => a.dateTime.isBefore(now))
        .toList();
  }

  /// Every booking on today's date, soonest first, whatever its status.
  List<AdminAppointment> get todaysAppointments => appointments()
      .where((a) =>
          DateTime(a.dateTime.year, a.dateTime.month, a.dateTime.day) == today)
      .toList();

  /// Upcoming bookings where the donor looks unfit on the day.
  int get appointmentsWithWarnings => upcomingAppointments
      .where((a) => appointmentWarning(a.id) != null)
      .length;

  /// What the admin should look at first: requests that still need donors
  /// (most urgent first), bookings nobody has marked, and bookings with a
  /// heads-up. Empty means all clear.
  List<AttentionItem> get attentionItems {
    final items = <AttentionItem>[];

    final asking = _requests.where((r) => r.isActive).toList()
      ..sort((a, b) {
        final byUrgency = a.urgency.index.compareTo(b.urgency.index);
        return byUrgency != 0 ? byUrgency : b.postedAt.compareTo(a.postedAt);
      });
    for (final r in asking) {
      final n = r.stillNeeded;
      items.add(AttentionItem(
        AttentionKind.requestNeedsDonors,
        '${sourceName(r.hospitalId)} still needs $n more ${r.bloodGroup} '
        '${n == 1 ? 'donor' : 'donors'}',
        n,
      ));
    }

    final toMark = appointmentsToMark.length;
    if (toMark > 0) {
      items.add(AttentionItem(
        AttentionKind.appointmentsToMark,
        '$toMark ${toMark == 1 ? 'appointment is' : 'appointments are'} '
        'waiting to be marked Completed or No-show',
        toMark,
      ));
    }

    final warned = appointmentsWithWarnings;
    if (warned > 0) {
      items.add(AttentionItem(
        AttentionKind.appointmentWarnings,
        '$warned upcoming ${warned == 1 ? 'appointment has' : 'appointments have'} '
        'a heads-up about the donor',
        warned,
      ));
    }
    return items;
  }
  // ── Mock data ───────────────────────────────────────────────────────────

  static List<HospitalAccount> _mockHospitals() => const [
        HospitalAccount(
            id: 'hkl',
            name: 'Hospital Kuala Lumpur',
            email: 'hospital@gmail.com',
            staffCount: 3),
        HospitalAccount(
            id: 'selayang',
            name: 'Hospital Selayang',
            email: 'selayang@moh.gov.my',
            staffCount: 2),
        HospitalAccount(
            id: 'hukm',
            name: 'HUKM',
            email: 'hukm@ukm.edu.my',
            isActive: false),
      ];

  static List<HospitalRequest> _mockRequests(DateTime now) {
    DonorResponse r(String id, String name, String type, DateTime at,
            [ResponseStatus s = ResponseStatus.onTheWay]) =>
        DonorResponse(
          donorId: id,
          donorName: name,
          bloodGroup: type,
          distanceKm: 3,
          respondedAt: at,
          status: s,
        );
    return [
      HospitalRequest(
        id: 'req-001',
        hospitalId: 'hkl',
        bloodGroup: 'O+',
        donorsNeeded: 5,
        urgency: Urgency.critical,
        note: 'Road accident patient in surgery.',
        postedAt: now.subtract(const Duration(minutes: 4)),
        responses: [
          r('dev-001', 'Jayson Wong', 'O+',
              now.subtract(const Duration(minutes: 3))),
          r('d-011', 'Wei Jie Koh', 'O+',
              now.subtract(const Duration(minutes: 2))),
        ],
      ),
      HospitalRequest(
        id: 'req-002',
        hospitalId: 'selayang',
        bloodGroup: 'B-',
        donorsNeeded: 2,
        urgency: Urgency.high,
        postedAt: now.subtract(const Duration(hours: 1)),
        responses: [
          r('d-002', 'Mei Ling Tan', 'O-',
              now.subtract(const Duration(minutes: 40)),
              ResponseStatus.donated),
        ],
      ),
      HospitalRequest(
        id: 'req-003',
        hospitalId: 'hkl',
        bloodGroup: 'A+',
        donorsNeeded: 1,
        urgency: Urgency.today,
        postedAt: now.subtract(const Duration(days: 1)),
        responses: [
          r('d-003', 'Arjun Singh', 'A+',
              now.subtract(const Duration(hours: 23)),
              ResponseStatus.donated),
        ],
      ),
      // Called off by an admin.
      HospitalRequest(
        id: 'req-004',
        hospitalId: bloodBankId,
        bloodGroup: 'B+',
        donorsNeeded: 3,
        urgency: Urgency.high,
        postedAt: now.subtract(const Duration(days: 3)),
        closedAt: now.subtract(const Duration(days: 2)),
        responses: [
          r('d-005', 'Daniel Lim', 'B+',
              now.subtract(const Duration(days: 3)),
              ResponseStatus.cancelled),
        ],
      ),
    ];
  }

  static List<AdminCampaign> _mockCampaigns(DateTime now) {
    DateTime day(int offset) => DateTime(now.year, now.month, now.day + offset);
    return [
      AdminCampaign(
        id: 'camp-001',
        title: 'World Blood Donor Day Drive',
        location: 'KLCC, Kuala Lumpur',
        description: 'All eligible donors welcome.',
        startDate: day(-3),
        endDate: day(1),
        bloodGroups: const ['A+', 'O+', 'O-'],
        joinedCount: 120,
      ),
      AdminCampaign(
        id: 'camp-002',
        title: 'Hospital Selayang Drive',
        location: 'Hospital Selayang',
        startDate: day(3),
        endDate: day(4),
        bloodGroups: const ['B+', 'AB+'],
        joinedCount: 48,
      ),
      AdminCampaign(
        id: 'camp-003',
        title: 'UTM Campus Drive',
        location: 'UTM Skudai, Johor',
        startDate: day(10),
        endDate: day(10),
        joinedCount: 22,
      ),
      AdminCampaign(
        id: 'camp-004',
        title: 'Merdeka Drive',
        location: 'Dataran Merdeka',
        startDate: day(-60),
        endDate: day(-58),
        joinedCount: 96,
      ),
      // Called off by an admin before it started.
      AdminCampaign(
        id: 'camp-005',
        title: 'Sunway Campus Drive',
        location: 'Sunway University',
        startDate: day(20),
        endDate: day(20),
        closedAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }

  static List<AdminAppointment> _mockAppointments(DateTime now) {
    AdminAppointment a(String id, String donor, String centre, int dayOffset,
            int hour, int minute, DonationType type,
            [AppointmentOutcome status = AppointmentOutcome.confirmed]) =>
        AdminAppointment(
          id: id,
          donorId: donor,
          centreId: centre,
          dateTime: DateTime(now.year, now.month, now.day + dayOffset, hour, minute),
          type: type,
          status: status,
        );
    const whole = DonationType.wholeBlood;
    return [
      a('appt-1', 'dev-001', 'pdn', 0, 9, 30, whole),
      a('appt-2', 'd-003', 'pdn', 0, 11, 0, DonationType.platelets),
      a('appt-3', 'd-006', 'hkl', 0, 14, 0, whole),
      a('appt-4', 'd-007', 'pdn', 1, 10, 0, whole),
      // Booked while still resting: the page shows a warning.
      a('appt-5', 'd-004', 'hukm', 2, 16, 30, whole),
      a('appt-6', 'd-002', 'hkl', -1, 15, 0, DonationType.plasma,
          AppointmentOutcome.completed),
      a('appt-7', 'd-005', 'hukm', -2, 9, 0, whole,
          AppointmentOutcome.noShow),
      a('appt-8', 'd-011', 'pdn', -1, 11, 0, whole,
          AppointmentOutcome.cancelled),
    ];
  }

  static List<DonorRecord> _mockDonors(DateTime now) {
    // Birthday today, so the age is exactly [age].
    DonorRecord d(String id, String name, String type, int age, int daysAgo,
            int count, String ic, String phone,
            {DonationType kind = DonationType.wholeBlood,
            bool active = true}) =>
        DonorRecord(
          id: id,
          name: name,
          email: '${name.split(' ').first.toLowerCase()}@example.com',
          bloodGroup: type,
          dateOfBirth: DateTime(now.year - age, now.month, now.day),
          icNumber: ic,
          phone: phone,
          donationCount: count,
          lastDonation: now.subtract(Duration(days: daysAgo)),
          lastDonationType: kind,
          isActive: active,
        );
    return [
      d('dev-001', 'Jayson Wong', 'O+', 25, 58, 7, '001231101234',
          '011-12345678'),
      d('d-002', 'Mei Ling Tan', 'O-', 31, 120, 12, '950412145521',
          '012-34569034'),
      d('d-003', 'Arjun Singh', 'A+', 28, 90, 4, '980720107710',
          '016-22012210'),
      d('d-004', 'Farah Nasir', 'O+', 35, 44, 9, '900305143308',
          '013-88774476'),
      d('d-005', 'Daniel Lim', 'B+', 22, 200, 2, '040918109042',
          '017-55508801'),
      d('d-006', 'Siti Aminah', 'O-', 41, 75, 15, '850101141156',
          '019-77616623'),
      d('d-007', 'Kevin Chong', 'AB+', 19, 61, 3, '070222104487',
          '011-33403390'),
      d('d-008', 'Priya Raj', 'A-', 33, 26, 6, '920814142265',
          '012-66707712'),
      // 67: outside the 18 to 65 range.
      d('d-009', 'Hafiz Munir', 'O+', 67, 300, 1, '580630058830',
          '014-12305509'),
      d('d-010', 'Grace Yeoh', 'B-', 29, 66, 5, '961111106674',
          '018-99001148',
          active: false),
      d('d-011', 'Wei Jie Koh', 'O+', 38, 80, 8, '870509145512',
          '010-45509988'),
      // Gave platelets 10 days ago: 14-day rest, so 4 days left.
      d('d-012', 'Nurul Huda', 'O+', 27, 10, 2, '990823148843',
          '011-26605531',
          kind: DonationType.platelets),
    ];
  }
}