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

  /// The centre's id on our map (empty for the fixed list).
  final String centreId;
  final String centreName;
  final String centreAddress;
  final DateTime dateTime;
  final DonationType donationType;
  final AppointmentStatus status;
  final String bloodGroup;

  const AppointmentModel({
    required this.id,
    this.centreId = '',
    required this.centreName,
    required this.centreAddress,
    required this.dateTime,
    required this.donationType,
    required this.status,
    required this.bloodGroup,
  });

  /// Whether the 48-hour reschedule/cancel window is still open.
  /// Actual enforcement is server-side; this is UI-only feedback.
  bool get canModify => dateTime.difference(DateTime.now()).inHours > 48;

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

/// The short code a donor shows at the desk. It comes from the booking id,
/// so the donor app and the staff site always agree and nothing is stored.
String checkInCode(String appointmentId) {
  final clean = appointmentId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
  final tail = clean.length <= 6 ? clean : clean.substring(clean.length - 6);
  return tail.toUpperCase();
}

/// True when [typed] is the code for [appointmentId] (spaces and case ignored).
bool checkInCodeMatches(String appointmentId, String typed) =>
    typed.replaceAll(' ', '').toUpperCase() == checkInCode(appointmentId);

/// "10:00 AM" on a day, as one moment. The Book and Reschedule forms pick
/// the day and the time separately.
DateTime atTime(DateTime day, String label) {
  final parts = label.split(RegExp(r'[: ]'));
  var hour = int.parse(parts[0]) % 12;
  if (parts.last.toUpperCase() == 'PM') hour += 12;
  return DateTime(day.year, day.month, day.day, hour, int.parse(parts[1]));
}

/// The times a donor can book at a centre.
const bookingTimes = [
  '9:00 AM',
  '10:00 AM',
  '11:00 AM',
  '12:00 PM',
  '2:00 PM',
  '3:00 PM',
  '4:00 PM',
  '5:00 PM',
  '6:00 PM',
  '7:00 PM',
];

/// The times in [bookingTimes] still ahead of [now] on [day]. On a later day
/// that is all of them; today only has the later slots.
List<String> bookableTimes(DateTime day, DateTime now) => [
  for (final t in bookingTimes)
    if (atTime(day, t).isAfter(now)) t,
];
