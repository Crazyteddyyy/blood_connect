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
  }) =>
      DonorRecord(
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
