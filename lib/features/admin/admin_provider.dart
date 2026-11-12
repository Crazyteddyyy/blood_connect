import 'package:flutter/foundation.dart';

import '../appointments/appointment_model.dart';
import '../home/donor_progress.dart' show restDays;
import 'admin_models.dart';

/// Everything the Blood Bank Admin can do. Mock data in memory for now.
/// TODO(firebase): donors -> Firestore `users` where role == 'donor';
/// audit -> `auditLog`. Disabling also needs to switch off the Firebase
/// Auth account, which only a Cloud Function (admin SDK) can do.
class AdminProvider extends ChangeNotifier {
  AdminProvider({DateTime Function()? clock, List<DonorRecord>? donors})
      : _now = clock ?? DateTime.now {
    _donors = donors ?? _mockDonors(_now());
  }

  final DateTime Function() _now;
  late List<DonorRecord> _donors;
  final List<AuditEntry> _audit = [];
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
    _audit.add(AuditEntry(
      id: 'aud-${_nextId++}',
      message: active ? 'Account enabled' : 'Account disabled',
      by: by,
      at: _now(),
      donorId: donorId,
    ));
    notifyListeners();
  }

  DonorRecord _get(String id) {
    final d = donorById(id);
    if (d == null) throw ArgumentError.value(id, 'donorId', 'No such donor');
    return d;
  }

  // ── Mock data ───────────────────────────────────────────────────────────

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