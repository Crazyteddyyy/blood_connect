import '../appointments/appointment_model.dart';

/// Where a donor stands, worked out from their record, never stored.
/// If more than one applies, the first in this list wins.
enum DonorStatus { disabled, ageOut, resting, eligible }

extension DonorStatusLabel on DonorStatus {
  String get label => switch (this) {
    DonorStatus.disabled => 'Disabled',
    DonorStatus.ageOut => 'Outside age range',
    DonorStatus.resting => 'Resting',
    DonorStatus.eligible => 'Eligible',
  };
}

/// A registered donor as the blood bank admin sees them.
///
/// The admin can see IC and phone only masked on screen. The full values
/// stay in the record for the server to use.
class DonorRecord {
  final String id;
  final String name;
  final String email;
  final String bloodGroup;
  final DateTime dateOfBirth;
  final String icNumber;
  final String phone;
  final int donationCount;
  final DateTime? lastDonation;
  final DonationType? lastDonationType;
  final bool isActive;

  const DonorRecord({
    required this.id,
    required this.name,
    required this.email,
    required this.bloodGroup,
    required this.dateOfBirth,
    required this.icNumber,
    required this.phone,
    this.donationCount = 0,
    this.lastDonation,
    this.lastDonationType,
    this.isActive = true,
  });

  /// "001231101234" -> "••••••-••-1234". Only the last 4 digits show.
  String get maskedIc {
    final digits = icNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) return '••••••-••-••••';
    return '••••••-••-${digits.substring(digits.length - 4)}';
  }

  /// "011-12345678" -> "011-•••• 5678". Prefix and last 4 digits show.
  String get maskedPhone {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) return '•••-•••• ••••';
    return '${digits.substring(0, 3)}-•••• '
        '${digits.substring(digits.length - 4)}';
  }

  DonorRecord copyWith({
    bool? isActive,
    int? donationCount,
    DateTime? lastDonation,
    DonationType? lastDonationType,
  }) => DonorRecord(
    id: id,
    name: name,
    email: email,
    bloodGroup: bloodGroup,
    dateOfBirth: dateOfBirth,
    icNumber: icNumber,
    phone: phone,
    donationCount: donationCount ?? this.donationCount,
    lastDonation: lastDonation ?? this.lastDonation,
    lastDonationType: lastDonationType ?? this.lastDonationType,
    isActive: isActive ?? this.isActive,
  );
}

/// One line in the eligibility check: what was checked and how it went.
class EligibilityItem {
  final String label;
  final bool passed;

  /// The facts behind it, e.g. "Last gave blood 58 days ago".
  final String detail;

  const EligibilityItem(this.label, this.passed, this.detail);
}

/// The result of "Verify eligibility". A hint for the admin only:
/// the nurse still screens every donor on the day.
class DonorEligibility {
  final List<EligibilityItem> items;
  const DonorEligibility(this.items);

  bool get isEligible => items.every((i) => i.passed);
}

/// Something an admin changed, kept so changes can be traced.
class AuditEntry {
  final String id;
  final String message;
  final String by;
  final DateTime at;

  /// Set when the change is about one donor.
  final String? donorId;

  const AuditEntry({
    required this.id,
    required this.message,
    required this.by,
    required this.at,
    this.donorId,
  });
}

// ─── Campaigns ───────────────────────────────────────────────────────────────

/// Where a campaign is in time, worked out from its dates and whether an
/// admin closed it. If more than one applies, the first in this list wins.
enum CampaignPhase { closed, ended, upcoming, active }

extension CampaignPhaseLabel on CampaignPhase {
  String get label => switch (this) {
    CampaignPhase.closed => 'Closed',
    CampaignPhase.ended => 'Ended',
    CampaignPhase.upcoming => 'Upcoming',
    CampaignPhase.active => 'Active',
  };
}

/// A blood drive the blood bank publishes for donors.
/// Dates are whole days (no time of day).
class AdminCampaign {
  final String id;
  final String title;
  final String location;
  final String description;
  final DateTime startDate;
  final DateTime endDate;

  /// Blood types the drive asks for. Empty means any type.
  final List<String> bloodGroups;
  final int joinedCount;

  /// Set when an admin stops the campaign early.
  final DateTime? closedAt;

  /// A cover photo as base64 text (a small JPEG), or null.
  final String? coverPhoto;

  const AdminCampaign({
    required this.id,
    required this.title,
    required this.location,
    required this.startDate,
    required this.endDate,
    this.description = '',
    this.bloodGroups = const [],
    this.joinedCount = 0,
    this.closedAt,
    this.coverPhoto,
  });

  /// The biggest cover photo we save, as base64 text. Firestore holds 1 MB
  /// per document, so this leaves room for the rest.
  static const maxCoverPhotoLength = 600000;

  bool get asksForAnyType => bloodGroups.isEmpty;

  /// How long a finished campaign stays on the donors' Campaigns page.
  static const donorVisibleAfterFinish = Duration(days: 2);

  /// When it finished: the moment an admin closed it, or the end of its last
  /// day. For a campaign still running this is in the future.
  DateTime get finishedAt =>
      closedAt ?? DateTime(endDate.year, endDate.month, endDate.day + 1);

  /// True once it has been finished for [donorVisibleAfterFinish]. Donors
  /// no longer see it then. (The admin still does, until it is removed.)
  bool isHiddenFromDonors(DateTime now) =>
      !now.isBefore(finishedAt.add(donorVisibleAfterFinish));

  AdminCampaign copyWith({DateTime? closedAt, int? joinedCount}) =>
      AdminCampaign(
        id: id,
        title: title,
        location: location,
        description: description,
        startDate: startDate,
        endDate: endDate,
        bloodGroups: bloodGroups,
        joinedCount: joinedCount ?? this.joinedCount,
        closedAt: closedAt ?? this.closedAt,
        coverPhoto: coverPhoto,
      );
}

// ─── Appointments ────────────────────────────────────────────────────────────

enum AppointmentOutcome { confirmed, completed, noShow, cancelled }

extension AppointmentOutcomeLabel on AppointmentOutcome {
  String get label => switch (this) {
    AppointmentOutcome.confirmed => 'Confirmed',
    AppointmentOutcome.completed => 'Completed',
    AppointmentOutcome.noShow => 'No-show',
    AppointmentOutcome.cancelled => 'Cancelled',
  };
}

/// A donor's booking at a centre, as the admin schedules it.
class AdminAppointment {
  final String id;
  final String donorId;
  final String centreId;
  final DateTime dateTime;
  final DonationType type;
  final AppointmentOutcome status;

  /// True when the donor answered the health questions before booking.
  final bool healthChecked;

  const AdminAppointment({
    required this.id,
    required this.donorId,
    required this.centreId,
    required this.dateTime,
    required this.type,
    this.status = AppointmentOutcome.confirmed,
    this.healthChecked = false,
  });

  AdminAppointment copyWith({AppointmentOutcome? status, DateTime? dateTime}) =>
      AdminAppointment(
        id: id,
        donorId: donorId,
        centreId: centreId,
        dateTime: dateTime ?? this.dateTime,
        type: type,
        status: status ?? this.status,
        healthChecked: healthChecked,
      );
}

// ─── Hospital accounts ───────────────────────────────────────────────────────

/// A hospital that may post emergency requests. Only an admin creates these.
class HospitalAccount {
  final String id;
  final String name;

  /// Login email for the first staff member.
  final String email;
  final int staffCount;
  final bool isActive;

  const HospitalAccount({
    required this.id,
    required this.name,
    required this.email,
    this.staffCount = 1,
    this.isActive = true,
  });

  HospitalAccount copyWith({bool? isActive}) => HospitalAccount(
    id: id,
    name: name,
    email: email,
    staffCount: staffCount,
    isActive: isActive ?? this.isActive,
  );
}

// ─── Reports ─────────────────────────────────────────────────────────────────

/// One line of a report: "Donors / Eligible now / 7".
class ReportRow {
  final String section;
  final String item;
  final String value;

  /// 0 to 1, for a bar next to the value. Null = no bar.
  final double? share;

  const ReportRow(this.section, this.item, this.value, {this.share});
}

/// A snapshot of the numbers, as of [generatedAt]. Everything in it is
/// counted from the data on screen. Nothing is estimated.
class AdminReport {
  final DateTime generatedAt;
  final List<ReportRow> rows;

  const AdminReport(this.generatedAt, this.rows);

  /// The section names, in order.
  List<String> get sections => {for (final r in rows) r.section}.toList();

  List<ReportRow> inSection(String section) =>
      rows.where((r) => r.section == section).toList();

  /// Comma-separated text that opens in Excel or Google Sheets.
  String toCsv() {
    final d = generatedAt;
    final date =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    final lines = <String>[
      'Blood Connect report,$date',
      'Section,Item,Value',
      for (final r in rows)
        '${_csv(r.section)},${_csv(r.item)},${_csv(r.value)}',
    ];
    return '${lines.join('\n')}\n';
  }

  /// Quotes a cell if it holds a comma, quote or new line.
  static String _csv(String cell) {
    if (!cell.contains(RegExp(r'[",\n\r]'))) return cell;
    return '"${cell.replaceAll('"', '""')}"';
  }
}

// ─── Dashboard ───────────────────────────────────────────────────────────────

/// What kind of thing needs the admin's attention.
enum AttentionKind {
  requestNeedsDonors,
  appointmentsToMark,
  appointmentWarnings,
}

/// One line in "Needs attention" on the Dashboard.
class AttentionItem {
  final AttentionKind kind;
  final String message;

  /// How many (donors still needed, appointments, ...).
  final int count;

  const AttentionItem(this.kind, this.message, this.count);
}
