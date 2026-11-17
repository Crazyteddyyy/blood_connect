import '../appointments/appointment_model.dart';

/// One completed donation. Real ones come from completed appointments;
/// the fixed list below is for offline work and the tests.
class DonationRecord {
  final String id;
  final String centreName;
  final String centreAddress;
  final DateTime dateTime;
  final DonationType donationType;
  final int volumeMl;
  final String bloodGroup;

  const DonationRecord({
    required this.id,
    required this.centreName,
    required this.centreAddress,
    required this.dateTime,
    required this.donationType,
    required this.volumeMl,
    required this.bloodGroup,
  });

  /// Lets the History list reuse PastAppointmentDetailScreen.
  AppointmentModel toAppointment() => AppointmentModel(
        id: id,
        centreName: centreName,
        centreAddress: centreAddress,
        dateTime: dateTime,
        donationType: donationType,
        status: AppointmentStatus.completed,
        bloodGroup: bloodGroup,
      );

  // ── Mock data (newest first) ───────────────────────────────────
  static List<DonationRecord> get mock => [
        DonationRecord(
          id: 'don-007',
          centreName: 'Hospital Kuala Lumpur',
          centreAddress: 'Jalan Pahang, Kuala Lumpur',
          dateTime: DateTime(2026, 9, 3, 14, 0),
          donationType: DonationType.wholeBlood,
          volumeMl: 500,
          bloodGroup: 'O−',
        ),
        DonationRecord(
          id: 'don-006',
          centreName: 'Pusat Darah Negara',
          centreAddress: 'Jalan Tun Razak, Kuala Lumpur',
          dateTime: DateTime(2026, 7, 10, 9, 0),
          donationType: DonationType.platelets,
          volumeMl: 250,
          bloodGroup: 'O−',
        ),
        DonationRecord(
          id: 'don-005',
          centreName: 'HUKM',
          centreAddress: 'Jalan Yaacob Latif, Cheras',
          dateTime: DateTime(2026, 5, 15, 11, 0),
          donationType: DonationType.wholeBlood,
          volumeMl: 500,
          bloodGroup: 'O−',
        ),
        DonationRecord(
          id: 'don-004',
          centreName: 'Hospital Kuala Lumpur',
          centreAddress: 'Jalan Pahang, Kuala Lumpur',
          dateTime: DateTime(2026, 2, 8, 10, 0),
          donationType: DonationType.wholeBlood,
          volumeMl: 500,
          bloodGroup: 'O−',
        ),
        DonationRecord(
          id: 'don-003',
          centreName: 'Pusat Darah Negara',
          centreAddress: 'Jalan Tun Razak, Kuala Lumpur',
          dateTime: DateTime(2025, 11, 20, 9, 0),
          donationType: DonationType.plasma,
          volumeMl: 600,
          bloodGroup: 'O−',
        ),
        DonationRecord(
          id: 'don-002',
          centreName: 'Hospital Selayang',
          centreAddress: 'Lebuhraya Selayang-Kepong, Selangor',
          dateTime: DateTime(2025, 8, 2, 15, 0),
          donationType: DonationType.wholeBlood,
          volumeMl: 500,
          bloodGroup: 'O−',
        ),
        DonationRecord(
          id: 'don-001',
          centreName: 'Hospital Kuala Lumpur',
          centreAddress: 'Jalan Pahang, Kuala Lumpur',
          dateTime: DateTime(2025, 5, 12, 10, 0),
          donationType: DonationType.wholeBlood,
          volumeMl: 500,
          bloodGroup: 'O−',
        ),
      ];
}
