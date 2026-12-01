import '../appointments/appointment_model.dart';
import '../home/donor_progress.dart';

/// How fast the hospital needs the blood.
enum Urgency { critical, high, today }

extension UrgencyInfo on Urgency {
  String get label => switch (this) {
        Urgency.critical => 'Critical',
        Urgency.high => 'High',
        Urgency.today => 'Today',
      };

  /// Time window shown to donors.
  Duration get window => switch (this) {
        Urgency.critical => const Duration(hours: 2),
        Urgency.high => const Duration(hours: 6),
        Urgency.today => const Duration(hours: 24),
      };
}

/// Worked out from the numbers, never stored, so it can't go stale.
enum RequestStatus { open, partlyFilled, fulfilled, closed }

extension RequestStatusLabel on RequestStatus {
  String get label => switch (this) {
        RequestStatus.open => 'Open',
        RequestStatus.partlyFilled => 'Partly filled',
        RequestStatus.fulfilled => 'Fulfilled',
        RequestStatus.closed => 'Closed',
      };
}

/// Where one donor is with a request.
enum ResponseStatus { onTheWay, arrived, donated, cancelled }

/// A donor who tapped "I Will Donate".
class DonorResponse {
  final String donorId;
  final String donorName;
  final String bloodGroup;
  final double distanceKm;
  final DateTime respondedAt;
  final ResponseStatus status;

  const DonorResponse({
    required this.donorId,
    required this.donorName,
    required this.bloodGroup,
    required this.distanceKm,
    required this.respondedAt,
    this.status = ResponseStatus.onTheWay,
  });

  /// Rough city driving time at ~30 km/h.
  int get driveMinutes => (distanceKm / 30 * 60).ceil().clamp(1, 999);

  DonorResponse copyWith({ResponseStatus? status}) => DonorResponse(
        donorId: donorId,
        donorName: donorName,
        bloodGroup: bloodGroup,
        distanceKm: distanceKm,
        respondedAt: respondedAt,
        status: status ?? this.status,
      );
}

/// An emergency request posted by a hospital.
class HospitalRequest {
  final String id;
  final String hospitalId;

  /// Copied onto the request so donors can see who needs blood. Donors can't
  /// read the hospitals list.
  final String hospitalName;
  final String bloodGroup;
  final int donorsNeeded;
  final Urgency urgency;
  final String note;
  final DateTime postedAt;
  final DateTime? closedAt;

  /// Set when enough donors have given blood. Donors who have not answered
  /// stop seeing the request. Donors cannot see each other's answers, so the
  /// staff side writes this for them.
  final DateTime? filledAt;
  final List<DonorResponse> responses;

  /// Donors the hospital alerted by hand from Find Donors.
  final Set<String> alertedDonorIds;

  /// Units the blood bank said it can send. Null = not asked yet.
  final int? bankUnitsOffered;
  final bool bankAsked;

  const HospitalRequest({
    required this.id,
    required this.hospitalId,
    this.hospitalName = '',
    required this.bloodGroup,
    required this.donorsNeeded,
    required this.urgency,
    required this.postedAt,
    this.note = '',
    this.closedAt,
    this.filledAt,
    this.responses = const [],
    this.alertedDonorIds = const {},
    this.bankUnitsOffered,
    this.bankAsked = false,
  });

  int get donated =>
      responses.where((r) => r.status == ResponseStatus.donated).length;

  int get onTheWay =>
      responses.where((r) => r.status == ResponseStatus.onTheWay).length;

  int get stillNeeded => (donorsNeeded - donated).clamp(0, donorsNeeded);

  /// 0.0 to 1.0, for the progress bar.
  double get progress => donorsNeeded == 0 ? 1 : donated / donorsNeeded;

  bool get isClosed => closedAt != null;

  /// When donors stop seeing this request: its time window (from how urgent
  /// it was) after it was posted.
  DateTime get expiresAt => postedAt.add(urgency.window);

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);

  RequestStatus get status {
    if (isClosed) return RequestStatus.closed;
    if (donated >= donorsNeeded) return RequestStatus.fulfilled;
    if (donated > 0) return RequestStatus.partlyFilled;
    return RequestStatus.open;
  }

  /// Still taking donors: not closed and not yet filled.
  bool get isActive =>
      status == RequestStatus.open || status == RequestStatus.partlyFilled;

  HospitalRequest copyWith({
    DateTime? closedAt,
    DateTime? filledAt,
    List<DonorResponse>? responses,
    Set<String>? alertedDonorIds,
    int? bankUnitsOffered,
    bool? bankAsked,
  }) =>
      HospitalRequest(
        id: id,
        hospitalId: hospitalId,
        hospitalName: hospitalName,
        bloodGroup: bloodGroup,
        donorsNeeded: donorsNeeded,
        urgency: urgency,
        note: note,
        postedAt: postedAt,
        closedAt: closedAt ?? this.closedAt,
        filledAt: filledAt ?? this.filledAt,
        responses: responses ?? this.responses,
        alertedDonorIds: alertedDonorIds ?? this.alertedDonorIds,
        bankUnitsOffered: bankUnitsOffered ?? this.bankUnitsOffered,
        bankAsked: bankAsked ?? this.bankAsked,
      );
}

/// A registered donor as the hospital sees them. No phone number or IC:
/// hospitals contact donors through the app only.
class DonorCandidate {
  final String id;
  final String name;
  final String bloodGroup;
  final double distanceKm;
  final DateTime? lastDonation;
  final DonationType? lastDonationType;

  /// The area the donor chose to share (about 1 km of room), or null.
  final double? lat;
  final double? lng;

  const DonorCandidate({
    required this.id,
    required this.name,
    required this.bloodGroup,
    required this.distanceKm,
    this.lastDonation,
    this.lastDonationType,
    this.lat,
    this.lng,
  });

  /// The same donor, with the distance from a hospital filled in.
  DonorCandidate withDistance(double km) => DonorCandidate(
        id: id,
        name: name,
        bloodGroup: bloodGroup,
        distanceKm: km,
        lastDonation: lastDonation,
        lastDonationType: lastDonationType,
        lat: lat,
        lng: lng,
      );

  /// Days of rest still left, 0 when they can donate.
  int restDaysLeft(DateTime now) {
    final last = lastDonation;
    if (last == null) return 0;
    final rest = restDays[lastDonationType ?? DonationType.wholeBlood]!;
    final day = DateTime(now.year, now.month, now.day);
    final lastDay = DateTime(last.year, last.month, last.day);
    final left = rest - day.difference(lastDay).inDays;
    return left < 0 ? 0 : left;
  }

  bool canDonateNow(DateTime now) => restDaysLeft(now) == 0;
}

/// The hospital asked the blood bank for units of one type.
/// [unitsOffered] is what the bank said it can send (never more than
/// it has in stock).
class BankOrder {
  final String id;
  final String bloodGroup;
  final int unitsAsked;
  final int unitsOffered;
  final DateTime askedAt;

  /// Who asked. Filled in for real orders, so the admin can see them.
  final String hospitalId;
  final String hospitalName;

  /// Waiting for the admin, sent (all or some), or declined.
  final BankOrderStatus status;

  const BankOrder({
    required this.id,
    required this.bloodGroup,
    required this.unitsAsked,
    required this.unitsOffered,
    required this.askedAt,
    this.hospitalId = '',
    this.hospitalName = '',
    this.status = BankOrderStatus.sent,
  });

  bool get isWaiting => status == BankOrderStatus.waiting;
  bool get isFull => unitsOffered >= unitsAsked;
}

enum BankOrderStatus { waiting, sent, declined }

/// Blood bank stock for one blood type.
class BankStock {
  final String bloodGroup;
  final int units;

  const BankStock(this.bloodGroup, this.units);

  /// Good 15+, Low 5-14, Critical under 5.
  StockLevel get level => units >= 15
      ? StockLevel.good
      : units >= 5
          ? StockLevel.low
          : StockLevel.critical;
}

enum StockLevel { good, low, critical }
