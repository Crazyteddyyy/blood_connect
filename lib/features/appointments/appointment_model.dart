enum AppointmentStatus { confirmed, completed, cancelled }

enum DonationType { wholeBlood, platelets, plasma }

extension DonationTypeLabel on DonationType {
  String get label {
    switch (this) {
      case DonationType.wholeBlood:
        return 'Whole Blood';
      case DonationType.platelets:
        return 'Platelets';
      case DonationType.plasma:
        return 'Plasma';
    }
  }
}

class AppointmentModel {
  final String id;
  final String centreName;
  final String centreAddress;
  final DateTime dateTime;
  final DonationType donationType;
  final AppointmentStatus status;
  final String bloodGroup;

  const AppointmentModel({
    required this.id,
    required this.centreName,
    required this.centreAddress,
    required this.dateTime,
    required this.donationType,
    required this.status,
    required this.bloodGroup,
  });

  /// Whether the 48-hour reschedule/cancel window is still open.
  /// Actual enforcement is server-side; this is UI-only feedback.
  bool get canModify =>
      dateTime.difference(DateTime.now()).inHours > 48;

  // ── Mock data ──────────────────────────────────────────────────
  static List<AppointmentModel> get mockUpcoming => [
        AppointmentModel(
          id: 'appt-001',
          centreName: 'Pusat Darah Negara',
          centreAddress: 'Jalan Tun Razak, Kuala Lumpur',
          dateTime: DateTime.now().add(const Duration(days: 10, hours: 10)),
          donationType: DonationType.wholeBlood,
          status: AppointmentStatus.confirmed,
          bloodGroup: 'O−',
        ),
      ];

  static List<AppointmentModel> get mockPast => [
        AppointmentModel(
          id: 'appt-002',
          centreName: 'Hospital Kuala Lumpur',
          centreAddress: 'Jalan Pahang, Kuala Lumpur',
          dateTime: DateTime(2026, 9, 3, 14, 0),
          donationType: DonationType.wholeBlood,
          status: AppointmentStatus.completed,
          bloodGroup: 'O−',
        ),
        AppointmentModel(
          id: 'appt-003',
          centreName: 'Pusat Darah Negara',
          centreAddress: 'Jalan Tun Razak, Kuala Lumpur',
          dateTime: DateTime(2026, 7, 10, 9, 0),
          donationType: DonationType.platelets,
          status: AppointmentStatus.completed,
          bloodGroup: 'O−',
        ),
      ];
}
