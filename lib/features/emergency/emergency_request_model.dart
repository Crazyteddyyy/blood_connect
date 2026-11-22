import '../hospital/hospital_models.dart';
import '../map/centre_model.dart';

class EmergencyRequest {
  final String id;
  final String hospitalName;
  final String hospitalAddress;
  final String bloodGroup;
  final double distanceKm;
  final DateTime postedAt;
  final bool isUrgent;

  /// Centre id from CentreModel.mock, used for the map and directions.
  final String centreId;

  /// Donors the hospital asked for, and how many said "I Will Donate".
  final int donorsNeeded;
  final int donorsConfirmed;

  /// Short note from the hospital.
  final String note;

  /// True for a real request. Donors can't see how many others said yes, so
  /// the progress bar is left out.
  final bool isLive;

  const EmergencyRequest({
    required this.id,
    required this.hospitalName,
    required this.hospitalAddress,
    required this.bloodGroup,
    required this.distanceKm,
    required this.postedAt,
    required this.centreId,
    this.isUrgent = true,
    this.donorsNeeded = 1,
    this.donorsConfirmed = 0,
    this.note = '',
    this.isLive = false,
  });

  /// A real request. Distance is not known yet, and the address and map
  /// are only shown for hospitals that are on our own map.
  factory EmergencyRequest.fromRequest(HospitalRequest r,
      {double distanceKm = 0}) {
    final centre = CentreModel.byId(r.hospitalId);
    return EmergencyRequest(
      id: r.id,
      hospitalName: r.hospitalName.isNotEmpty
          ? r.hospitalName
          : (centre?.name ?? 'Hospital'),
      hospitalAddress: centre?.address ?? '',
      bloodGroup: r.bloodGroup,
      distanceKm: distanceKm,
      postedAt: r.postedAt,
      centreId: centre?.id ?? '',
      isUrgent: r.urgency != Urgency.today,
      donorsNeeded: r.donorsNeeded,
      note: r.note,
      isLive: true,
    );
  }

  String get minutesAgoLabel {
    final diff = DateTime.now().difference(postedAt).inMinutes;
    if (diff < 1) return 'Just now';
    if (diff == 1) return '1 min ago';
    if (diff < 60) return '$diff min ago';
    final h = diff ~/ 60;
    return h == 1 ? '1 hour ago' : '$h hours ago';
  }

  /// Rough city driving time at ~30 km/h. Real time comes from Directions.
  int get driveMinutes => (distanceKm / 30 * 60).ceil().clamp(1, 999);

  int get donorsStillNeeded =>
      (donorsNeeded - donorsConfirmed).clamp(0, donorsNeeded);

  /// Mock data — replace with real API response when backend is ready.
  static EmergencyRequest get mock => EmergencyRequest(
        id: 'req-001',
        hospitalName: 'Hospital Kuala Lumpur',
        hospitalAddress: 'Jalan Pahang, Kuala Lumpur',
        bloodGroup: 'O−',
        distanceKm: 2.4,
        postedAt: DateTime.now().subtract(const Duration(minutes: 4)),
        centreId: 'hkl',
        isUrgent: true,
        donorsNeeded: 5,
        donorsConfirmed: 2,
        note: 'Road accident patient in surgery. Needs blood within 2 hours.',
      );
}
