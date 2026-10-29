class EmergencyRequest {
  final String id;
  final String hospitalName;
  final String hospitalAddress;
  final String bloodGroup;
  final double distanceKm;
  final DateTime postedAt;
  final bool isUrgent;

  const EmergencyRequest({
    required this.id,
    required this.hospitalName,
    required this.hospitalAddress,
    required this.bloodGroup,
    required this.distanceKm,
    required this.postedAt,
    this.isUrgent = true,
  });

  String get minutesAgoLabel {
    final diff = DateTime.now().difference(postedAt).inMinutes;
    if (diff < 1) return 'Just now';
    if (diff == 1) return '1 minute ago';
    return '$diff minutes ago';
  }

  /// Mock data — replace with real API response when backend is ready.
  static EmergencyRequest get mock => EmergencyRequest(
        id: 'req-001',
        hospitalName: 'Hospital Kuala Lumpur',
        hospitalAddress: 'Jalan Pahang, Kuala Lumpur · Open 24h',
        bloodGroup: 'O−',
        distanceKm: 2.4,
        postedAt: DateTime.now().subtract(const Duration(minutes: 4)),
        isUrgent: true,
      );
}
