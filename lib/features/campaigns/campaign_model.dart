import 'package:flutter/material.dart';

enum CampaignStatus { open, upcoming, closed }

extension CampaignStatusLabel on CampaignStatus {
  String get label {
    switch (this) {
      case CampaignStatus.open:
        return 'Open';
      case CampaignStatus.upcoming:
        return 'Upcoming';
      case CampaignStatus.closed:
        return 'Closed';
    }
  }
}

class CampaignModel {
  final String id;
  final String title;
  final String category;
  final String location;
  final String dateRange;
  final String timeRange;
  final String organiser;
  final String description;
  final List<String> bloodGroupsNeeded;
  final int joinedCount;
  final CampaignStatus status;

  /// Cover photo (bundled asset for now; storage URL later).
  final String coverImage;

  /// Fallback colour if the image fails to load.
  final List<Color> coverGradient;

  const CampaignModel({
    required this.id,
    required this.title,
    required this.category,
    required this.location,
    required this.dateRange,
    required this.timeRange,
    required this.organiser,
    required this.description,
    required this.bloodGroupsNeeded,
    required this.joinedCount,
    required this.status,
    required this.coverImage,
    required this.coverGradient,
  });

  /// True when this campaign asks for the donor's blood type.
  bool needsBloodGroup(String? group) =>
      group != null &&
      (bloodGroupsNeeded.contains(group) ||
          bloodGroupsNeeded.contains('All types'));

  // ── Local UI state (mock) ──────────────────────────────────────
  // Shared between list and detail so a Join on one shows on the other.
  // Replace with a provider + API call when the backend is wired.
  static final ValueNotifier<Set<String>> joined = ValueNotifier({});
  static final ValueNotifier<Set<String>> reminders = ValueNotifier({});

  static void toggle(ValueNotifier<Set<String>> set, String id) {
    final next = {...set.value};
    next.contains(id) ? next.remove(id) : next.add(id);
    set.value = next;
  }

  // ── Mock data ──────────────────────────────────────────────────
  static const List<CampaignModel> mock = [
    CampaignModel(
      id: 'camp-001',
      title: 'World Blood Donor Day Drive',
      category: 'Blood Drive',
      location: 'KLCC, Kuala Lumpur',
      dateRange: '30 Oct – 3 Nov 2026',
      timeRange: '9:00 AM – 5:00 PM',
      organiser: 'Pusat Darah Negara',
      description:
          'Join us for the annual World Blood Donor Day celebration at KLCC. '
          'All eligible donors are welcome. Refreshments provided after '
          'donation. Free health screening included.',
      bloodGroupsNeeded: ['O+', 'O−', 'A+'],
      joinedCount: 120,
      status: CampaignStatus.open,
      coverImage: 'assets/images/campaigns/camp_drive.jpg',
      coverGradient: [Color(0xFFC62828), Color(0xFFE53935), Color(0xFFFF5252)],
    ),
    CampaignModel(
      id: 'camp-002',
      title: 'Hospital Selayang Drive',
      category: 'Hospital Drive',
      location: 'Hospital Selayang',
      dateRange: '5 – 6 Nov 2026',
      timeRange: '8:30 AM – 4:00 PM',
      organiser: 'Hospital Selayang',
      description:
          'Hospital Selayang is running low on stock ahead of year-end. '
          'Walk-ins welcome at the main lobby blood bank counter.',
      bloodGroupsNeeded: ['B+', 'AB+'],
      joinedCount: 48,
      status: CampaignStatus.open,
      coverImage: 'assets/images/campaigns/camp_hospital.jpg',
      coverGradient: [Color(0xFF1565C0), Color(0xFF1976D2), Color(0xFF42A5F5)],
    ),
    CampaignModel(
      id: 'camp-003',
      title: 'UTM Campus Drive',
      category: 'University Drive',
      location: 'UTM Skudai, Johor',
      dateRange: '12 Nov 2026',
      timeRange: '10:00 AM – 3:00 PM',
      organiser: 'UTM Red Crescent Club',
      description:
          'Student-run donation drive at the UTM main hall. '
          'Registration opens one week before the event.',
      bloodGroupsNeeded: ['All types'],
      joinedCount: 22,
      status: CampaignStatus.upcoming,
      coverImage: 'assets/images/campaigns/camp_university.jpg',
      coverGradient: [Color(0xFFE65100), Color(0xFFF57C00), Color(0xFFFFB74D)],
    ),
  ];
}
