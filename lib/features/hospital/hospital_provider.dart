import 'dart:async';

import 'package:flutter/foundation.dart';

import '../appointments/appointment_model.dart';
import '../../core/services/location_service.dart';
import '../map/centre_model.dart';
import 'blood_compatibility.dart';
import '../admin/bank_order_repository.dart';
import '../admin/stock_repository.dart';
import 'donor_directory.dart';
import 'hospital_models.dart';
import 'request_repository.dart';

/// Everything the Healthcare Provider side can do, for one hospital.
///
/// Everything comes from Firestore through repositories (requests, donors,
/// blood bank stock and asks). With none given, it uses pretend data in
/// memory, which is how the tests and offline work run.
class HospitalProvider extends ChangeNotifier {
  HospitalProvider({
    String hospitalId = 'hkl',
    RequestRepository? repository,
    DonorDirectory? donorDirectory,
    StockRepository? stockRepository,
    BankOrderRepository? bankOrderRepository,
    DateTime Function()? clock,
    List<HospitalRequest>? requests,
    List<DonorCandidate>? donors,
    Map<String, int>? stock,
  })  : _homeHospital = hospitalId,
        _repo = repository,
        _directory = donorDirectory,
        _stockRepo = stockRepository,
        _orderRepo = bankOrderRepository,
        _now = clock ?? DateTime.now,
        _donors = donors ??
            (donorDirectory == null
                ? _mockDonors(clock?.call() ?? DateTime.now())
                : []),
        _stock = stock ?? (stockRepository == null ? Map.of(_mockStock) : {}) {
    _requests = requests ?? (_repo == null ? _mockRequests(_now()) : []);
  }

  String _homeHospital;
  final RequestRepository? _repo;
  StreamSubscription<List<HospitalRequest>>? _sub;
  String? _syncError;

  String get hospitalId => _homeHospital;

  String? _hospitalName;

  /// The name donors see on a request.
  String get hospitalName =>
      _hospitalName ?? CentreModel.byId(_homeHospital)?.name ?? 'Hospital';

  /// True when requests are kept online, not in this device's memory.
  bool get isLive => _repo != null;

  /// Set when something could not be loaded or saved.
  String? get syncError => _syncError;

  /// Starts reading this hospital's requests. Call it once staff are logged
  /// in: before that, Firestore refuses. [forHospital] is from their profile.
  void connect({String? forHospital, String? hospitalName}) {
    _connectDonors();
    _connectStock();
    _connectOrders();
    final repo = _repo;
    if (repo == null) return;
    if (forHospital != null) _homeHospital = forHospital;
    if (hospitalName != null && hospitalName.isNotEmpty) {
      _hospitalName = hospitalName;
    }
    _sub?.cancel();
    _sub = repo.watch(hospitalId: _homeHospital).listen(
      (list) {
        _requests = list;
        _syncError = null;
        notifyListeners();
      },
      onError: (Object _) {
        _syncError = 'Could not load the requests.';
        notifyListeners();
      },
    );
  }

  void _connectOrders() {
    final orderRepo = _orderRepo;
    if (orderRepo == null) return;
    _orderSub?.cancel();
    _orderSub = orderRepo.watch(hospitalId: _homeHospital).listen(
      (list) {
        _orders = list;
        notifyListeners();
      },
      onError: (Object _) {
        _syncError = 'Could not load your asks.';
        notifyListeners();
      },
    );
  }

  void _connectStock() {
    final stockRepo = _stockRepo;
    if (stockRepo == null) return;
    _stockSub?.cancel();
    _stockSub = stockRepo.watch().listen(
      (units) {
        _stock = units;
        notifyListeners();
      },
      onError: (Object _) {
        _syncError = 'Could not load the blood bank stock.';
        notifyListeners();
      },
    );
  }

  /// Works out how far each donor who shared an area is from this hospital.
  /// A hospital with no place on our map, or a donor who shares nothing,
  /// stays at 0 (unknown).
  List<DonorCandidate> _withDistances(List<DonorCandidate> list) {
    final here = CentreModel.byId(_homeHospital);
    if (here == null) return list;
    return [
      for (final d in list)
        if (d.lat != null && d.lng != null)
          d.withDistance(_kmBetween(here.lat, here.lng, d.lat!, d.lng!))
        else
          d,
    ];
  }

  static double _kmBetween(
      double lat1, double lng1, double lat2, double lng2) {
    final km = LocationService.distanceMetres(lat1, lng1, lat2, lng2) / 1000;
    final r = (km * 10).round() / 10;
    return r < 0.1 ? 0.1 : r;
  }

  void _connectDonors() {
    final directory = _directory;
    if (directory == null) return;
    _donorSub?.cancel();
    _donorSub = directory.watch().listen(
      (list) {
        _donors = _withDistances(list);
        notifyListeners();
      },
      onError: (Object _) {
        _syncError = 'Could not load the donors.';
        notifyListeners();
      },
    );
  }

  @override
  void dispose() {
    _donorSub?.cancel();
    _stockSub?.cancel();
    _orderSub?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  /// Saves in the background. If it fails, the next snapshot puts the old
  /// data back and this says why.
  void _save(Future<void>? write) {
    write?.catchError((Object _) {
      _syncError = 'Could not save. Check your connection and try again.';
      notifyListeners();
    });
  }
  final DateTime Function() _now;
  List<DonorCandidate> _donors;
  final DonorDirectory? _directory;
  StreamSubscription<List<DonorCandidate>>? _donorSub;

  /// False when donors' distances are not known (real donors share no
  /// location yet). The pages then leave distance out.
  bool get hasDistances =>
      _directory == null || _donors.any((d) => d.distanceKm > 0);
  Map<String, int> _stock;
  final StockRepository? _stockRepo;
  StreamSubscription<Map<String, int>>? _stockSub;
  late List<HospitalRequest> _requests;
  List<BankOrder> _orders = [];
  final BankOrderRepository? _orderRepo;
  StreamSubscription<List<BankOrder>>? _orderSub;
  int _nextId = 100;

  /// How far away a donor can be and still be matched.
  static const defaultMaxKm = 10.0;
  static const maxDonorsPerRequest = 20;
  static const maxNoteLength = 300;

  // ── Reading ─────────────────────────────────────────────────────────────

  /// Newest first.
  List<HospitalRequest> get requests => List.unmodifiable(
      [..._requests]..sort((a, b) => b.postedAt.compareTo(a.postedAt)));

  List<HospitalRequest> get activeRequests =>
      requests.where((r) => r.isActive).toList();

  /// Fulfilled or closed.
  List<HospitalRequest> get pastRequests =>
      requests.where((r) => !r.isActive).toList();

  HospitalRequest? byId(String id) =>
      _requests.where((r) => r.id == id).firstOrNull;

  int get openCount => activeRequests.length;

  int get donorsOnTheWay =>
      activeRequests.fold(0, (sum, r) => sum + r.onTheWay);

  /// Requests that reached their donor count this calendar month.
  int get filledThisMonth {
    final now = _now();
    return _requests
        .where((r) =>
            r.donated >= r.donorsNeeded &&
            r.postedAt.year == now.year &&
            r.postedAt.month == now.month)
        .length;
  }

  List<BankStock> get bankStock => [
        for (final t in BloodCompatibility.types) BankStock(t, _stock[t] ?? 0),
      ];

  // ── Matching ────────────────────────────────────────────────────────────

  /// Donors who can safely give to [patientType], nearest first.
  /// Hides donors still in their rest period unless
  /// [canDonateNowOnly] is false.
  List<DonorCandidate> matchingDonors(
    String patientType, {
    double maxKm = defaultMaxKm,
    bool canDonateNowOnly = true,
    String query = '',
  }) {
    final now = _now();
    final q = query.trim().toLowerCase();
    return _donors
        .where((d) => BloodCompatibility.canGive(d.bloodGroup, patientType))
        .where((d) => d.distanceKm <= maxKm)
        .where((d) => !canDonateNowOnly || d.canDonateNow(now))
        .where((d) => q.isEmpty || d.name.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
  }

  /// "N donors can give to O+ within 10 km", shown before posting.
  int reachCount(String patientType) => matchingDonors(patientType).length;

  /// Matching donors for a request who haven't responded yet.
  List<DonorCandidate> suggestedDonors(String requestId) {
    final r = _get(requestId);
    final responded = r.responses.map((x) => x.donorId).toSet();
    return matchingDonors(r.bloodGroup)
        .where((d) => !responded.contains(d.id))
        .toList();
  }

  bool canDonateNow(DonorCandidate d) => d.canDonateNow(_now());
  int restDaysLeft(DonorCandidate d) => d.restDaysLeft(_now());

  /// Whole days since the donor last gave blood, or null if never.
  int? daysSinceLastDonation(DonorCandidate d) {
    final last = d.lastDonation;
    if (last == null) return null;
    final now = _now();
    return DateTime(now.year, now.month, now.day)
        .difference(DateTime(last.year, last.month, last.day))
        .inDays;
  }

  /// Open requests for exactly this patient type. Used by Find Donors to
  /// decide which request an "Alert" belongs to.
  List<HospitalRequest> activeRequestsFor(String patientType) {
    final type = BloodCompatibility.normalize(patientType);
    return activeRequests.where((r) => r.bloodGroup == type).toList();
  }

  // ── Blood bank ──────────────────────────────────────────────────────────

  static const maxUnitsPerAsk = 20;

  /// Newest first.
  List<BankOrder> get bankOrders => List.unmodifiable(_orders.reversed);

  /// Asks the blood bank for [units] of one exact blood type.
  /// Online, the ask is saved as waiting and the admin answers it. Offline,
  /// the pretend bank answers at once with what it has, up to what was asked.
  /// Either way the stock only goes down when the admin sends units.
  BankOrder askBank(String bloodGroup, int units) {
    final type = BloodCompatibility.normalize(bloodGroup);
    if (type == null) {
      throw ArgumentError.value(bloodGroup, 'bloodGroup', 'Not a blood type');
    }
    if (units < 1 || units > maxUnitsPerAsk) {
      throw ArgumentError.value(
          units, 'units', 'Must be 1 to $maxUnitsPerAsk');
    }
    final orderRepo = _orderRepo;
    final have = _stock[type] ?? 0;
    final order = orderRepo != null
        // A real ask: it waits for the admin to answer.
        ? BankOrder(
            id: orderRepo.newId(),
            bloodGroup: type,
            unitsAsked: units,
            unitsOffered: 0,
            askedAt: _now(),
            hospitalId: hospitalId,
            hospitalName: hospitalName,
            status: BankOrderStatus.waiting,
          )
        // Offline: the pretend bank answers at once from the stock.
        : BankOrder(
            id: 'ord-${_nextId++}',
            bloodGroup: type,
            unitsAsked: units,
            unitsOffered: units < have ? units : have,
            askedAt: _now(),
          );
    _orders = [..._orders, order];
    if (orderRepo != null) _save(orderRepo.add(order));
    notifyListeners();
    return order;
  }

  // ── Changing ────────────────────────────────────────────────────────────

  /// Posts a new request. Matching donors nearby get an alert.
  /// Throws [ArgumentError] for bad input.
  HospitalRequest postRequest({
    required String bloodGroup,
    required int donorsNeeded,
    required Urgency urgency,
    String note = '',
  }) {
    final type = BloodCompatibility.normalize(bloodGroup);
    if (type == null) {
      throw ArgumentError.value(bloodGroup, 'bloodGroup', 'Not a blood type');
    }
    if (donorsNeeded < 1 || donorsNeeded > maxDonorsPerRequest) {
      throw ArgumentError.value(donorsNeeded, 'donorsNeeded',
          'Must be 1 to $maxDonorsPerRequest');
    }
    final cleanNote = note.trim();
    if (cleanNote.length > maxNoteLength) {
      throw ArgumentError.value(
          note, 'note', 'At most $maxNoteLength characters');
    }
    final request = HospitalRequest(
      id: _repo?.newId() ?? 'req-${_nextId++}',
      hospitalId: hospitalId,
      hospitalName: hospitalName,
      bloodGroup: type,
      donorsNeeded: donorsNeeded,
      urgency: urgency,
      note: cleanNote,
      postedAt: _now(),
      // Donors see the request live while the app is open. Alerts to a closed
      // phone need a Cloud Function, which needs the paid Firebase plan.
      alertedDonorIds: matchingDonors(type).map((d) => d.id).toSet(),
    );
    _requests = [..._requests, request];
    _save(_repo?.post(request));
    notifyListeners();
    return request;
  }

  /// Alerts one more donor by hand, from Find Donors.
  void alertDonor(String requestId, String donorId) {
    final r = _getActive(requestId);
    final d = _donors.where((x) => x.id == donorId).firstOrNull;
    if (d == null) throw ArgumentError.value(donorId, 'donorId');
    if (!BloodCompatibility.canGive(d.bloodGroup, r.bloodGroup)) {
      throw StateError('${d.bloodGroup} cannot give to ${r.bloodGroup}');
    }
    if (!d.canDonateNow(_now())) {
      throw StateError('${d.name} is still in their rest period');
    }
    final alerted = {...r.alertedDonorIds, donorId};
    _replace(r.copyWith(alertedDonorIds: alerted));
    _save(_repo?.setAlerted(requestId, alerted));
  }

  /// A donor tapped "I Will Donate". Called by the donor side.
  void addResponse(String requestId, DonorCandidate donor) {
    final r = _getActive(requestId);
    if (!BloodCompatibility.canGive(donor.bloodGroup, r.bloodGroup)) {
      throw StateError('${donor.bloodGroup} cannot give to ${r.bloodGroup}');
    }
    if (r.responses.any((x) => x.donorId == donor.id)) return; // tapped twice
    final answer = DonorResponse(
      donorId: donor.id,
      donorName: donor.name,
      bloodGroup: donor.bloodGroup,
      distanceKm: donor.distanceKm,
      respondedAt: _now(),
    );
    _replace(r.copyWith(responses: [...r.responses, answer]));
    _save(_repo?.addResponse(r, answer));
  }

  /// On the way -> arrived at the hospital.
  void markArrived(String requestId, String donorId) => _move(requestId,
      donorId, from: ResponseStatus.onTheWay, to: ResponseStatus.arrived);

  /// Arrived -> donated. Fills one place on the request.
  void markDonated(String requestId, String donorId) => _move(requestId,
      donorId, from: ResponseStatus.arrived, to: ResponseStatus.donated);

  /// Stops the request. Donors still on the way are told to stop.
  void closeRequest(String requestId) {
    final r = _get(requestId);
    if (r.isClosed) return;
    final at = _now();
    _save(_repo?.close(r, at));
    _replace(r.copyWith(
      closedAt: at,
      responses: [
        for (final x in r.responses)
          x.status == ResponseStatus.onTheWay
              ? x.copyWith(status: ResponseStatus.cancelled)
              : x,
      ],
    ));
  }

  /// Asks the blood bank what it can send. The fake bank answers at once
  /// with stock of every safe type, capped at what's still needed.
  /// This is a quick look at the stock, not an order. Orders are made on the
  /// Blood Bank page and answered by the admin.
  void askBloodBank(String requestId) {
    final r = _getActive(requestId);
    final available = BloodCompatibility.safeDonorsFor(r.bloodGroup)
        .fold<int>(0, (sum, t) => sum + (_stock[t] ?? 0));
    final offer = available < r.stillNeeded ? available : r.stillNeeded;
    _replace(r.copyWith(bankAsked: true, bankUnitsOffered: offer));
    _save(_repo?.setBank(requestId, offered: offer));
  }

  // ── Helpers ─────────────────────────────────────────────────────────────

  HospitalRequest _get(String id) {
    final r = byId(id);
    if (r == null) throw ArgumentError.value(id, 'requestId', 'No request');
    return r;
  }

  HospitalRequest _getActive(String id) {
    final r = _get(id);
    if (r.isClosed) throw StateError('Request $id is closed');
    return r;
  }

  void _move(String requestId, String donorId,
      {required ResponseStatus from, required ResponseStatus to}) {
    final r = _getActive(requestId);
    final i = r.responses.indexWhere((x) => x.donorId == donorId);
    if (i < 0) throw ArgumentError.value(donorId, 'donorId', 'No response');
    if (r.responses[i].status != from) {
      throw StateError(
          'Donor is ${r.responses[i].status.name}, expected ${from.name}');
    }
    final list = [...r.responses];
    list[i] = list[i].copyWith(status: to);
    var updated = r.copyWith(responses: list);
    // Enough donors gave blood: donors who have not answered stop seeing it.
    if (to == ResponseStatus.donated &&
        updated.filledAt == null &&
        updated.donated >= updated.donorsNeeded) {
      updated = updated.copyWith(filledAt: _now());
      _save(_repo?.setFilled(requestId, updated.filledAt!));
    }
    _replace(updated);
    _save(_repo?.setResponseStatus(requestId, donorId, to));
  }

  void _replace(HospitalRequest r) {
    _requests = [for (final x in _requests) x.id == r.id ? r : x];
    notifyListeners();
  }

  // ── Mock data ───────────────────────────────────────────────────────────

  static const _mockStock = {
    'A+': 24, 'A-': 4, 'B+': 18, 'B-': 2,
    'AB+': 9, 'AB-': 1, 'O+': 6, 'O-': 3,
  };

  static List<DonorCandidate> _mockDonors(DateTime now) {
    DonorCandidate d(String id, String name, String type, double km,
            int daysAgo,
            [DonationType kind = DonationType.wholeBlood]) =>
        DonorCandidate(
          id: id,
          name: name,
          bloodGroup: type,
          distanceKm: km,
          lastDonation: now.subtract(Duration(days: daysAgo)),
          lastDonationType: kind,
        );
    return [
      d('dev-001', 'Jayson W.', 'O+', 2.4, 58),
      d('d-002', 'Mei Ling T.', 'O-', 3.1, 120),
      d('d-003', 'Arjun S.', 'A+', 1.8, 90),
      d('d-004', 'Farah N.', 'O+', 4.6, 44),
      d('d-005', 'Daniel L.', 'B+', 5.2, 200),
      d('d-006', 'Siti A.', 'O-', 6.9, 75),
      d('d-007', 'Kevin C.', 'AB+', 3.7, 61),
      d('d-008', 'Priya R.', 'A-', 8.1, 26),
      d('d-009', 'Hafiz M.', 'O+', 9.4, 300),
      d('d-010', 'Grace Y.', 'B-', 7.0, 66),
      d('d-011', 'Wei Jie K.', 'O+', 14.2, 80),
      // Gave platelets 10 days ago: 14-day rest, so 4 days left.
      d('d-012', 'Nurul H.', 'O+', 2.0, 10, DonationType.platelets),
    ];
  }

  static List<HospitalRequest> _mockRequests(DateTime now) => [
        HospitalRequest(
          id: 'req-001',
          hospitalId: 'hkl',
          bloodGroup: 'O+',
          donorsNeeded: 5,
          urgency: Urgency.critical,
          note: 'Road accident patient in surgery. Needs blood within 2 hours.',
          postedAt: now.subtract(const Duration(minutes: 4)),
          responses: [
            DonorResponse(
              donorId: 'dev-001',
              donorName: 'Jayson W.',
              bloodGroup: 'O+',
              distanceKm: 2.4,
              respondedAt: now.subtract(const Duration(minutes: 3)),
            ),
            DonorResponse(
              donorId: 'd-009',
              donorName: 'Hafiz M.',
              bloodGroup: 'O+',
              distanceKm: 9.4,
              respondedAt: now.subtract(const Duration(minutes: 2)),
            ),
          ],
        ),
        HospitalRequest(
          id: 'req-002',
          hospitalId: 'hkl',
          bloodGroup: 'B-',
          donorsNeeded: 2,
          urgency: Urgency.high,
          postedAt: now.subtract(const Duration(hours: 1)),
          responses: [
            DonorResponse(
              donorId: 'd-010',
              donorName: 'Grace Y.',
              bloodGroup: 'B-',
              distanceKm: 7.0,
              respondedAt: now.subtract(const Duration(minutes: 40)),
              status: ResponseStatus.arrived,
            ),
          ],
        ),
        HospitalRequest(
          id: 'req-000',
          hospitalId: 'hkl',
          bloodGroup: 'A+',
          donorsNeeded: 1,
          urgency: Urgency.today,
          note: 'Planned surgery.',
          postedAt: now.subtract(const Duration(days: 1)),
          responses: [
            DonorResponse(
              donorId: 'd-003',
              donorName: 'Arjun S.',
              bloodGroup: 'A+',
              distanceKm: 1.8,
              respondedAt: now.subtract(const Duration(hours: 23)),
              status: ResponseStatus.donated,
            ),
          ],
        ),
      ];
}
