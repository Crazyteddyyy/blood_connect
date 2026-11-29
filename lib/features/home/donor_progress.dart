import 'package:flutter/material.dart';

import '../appointments/appointment_model.dart';
import '../history/donation_record_model.dart';
import '../../core/theme/app_colors.dart';

/// Rest days needed after each donation type before the next one.
/// UI hint only: the server makes the real eligibility call.
const Map<DonationType, int> restDays = {
  DonationType.wholeBlood: 56,
  DonationType.platelets: 14,
  DonationType.plasma: 28,
};

/// Strips the time so day counts don't drift by hours.
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// When the donor can give again, based on their newest donation.
class EligibilityStatus {
  final DonationRecord? last;
  final DateTime today;

  EligibilityStatus(List<DonationRecord> records, {DateTime? now})
      : last = records.isEmpty
            ? null
            : (records.toList()
                  ..sort((a, b) => b.dateTime.compareTo(a.dateTime)))
                .first,
        today = _day(now ?? DateTime.now());

  int get totalDays => last == null ? 1 : restDays[last!.donationType]!;

  DateTime? get nextDate => last == null
      ? null
      : _day(last!.dateTime).add(Duration(days: totalDays));

  int get daysLeft {
    final next = nextDate;
    if (next == null) return 0;
    final left = next.difference(today).inDays;
    return left < 0 ? 0 : left;
  }

  int get daysSinceLast =>
      last == null ? 0 : today.difference(_day(last!.dateTime)).inDays;

  bool get canDonate => daysLeft == 0;

  /// 0.0 just after donating, 1.0 when ready again.
  double get progress =>
      last == null ? 1 : (1 - daysLeft / totalDays).clamp(0.0, 1.0);
}

/// A donor level, earned by number of donations.
class DonorLevel {
  final String name;
  final int minDonations;
  final Color color;
  final Color light;

  /// The tint behind the medal: pale in light mode, a soft glow in dark.
  Color get background => AppColors.dark
      ? Color.alphaBlend(color.withValues(alpha: 0.22), AppColors.surface)
      : light;

  const DonorLevel(this.name, this.minDonations, this.color, this.light);

  static const all = [
    DonorLevel('New Donor', 0, Color(0xFF6B7280), Color(0xFFF3F4F6)),
    DonorLevel('Bronze', 1, Color(0xFFA0522D), Color(0xFFF8EDE3)),
    DonorLevel('Silver', 5, Color(0xFF607D8B), Color(0xFFECEFF1)),
    DonorLevel('Gold', 10, Color(0xFFC79100), Color(0xFFFFF8E1)),
    DonorLevel('Platinum', 20, Color(0xFF5E35B1), Color(0xFFEDE7F6)),
  ];

  static DonorLevel forCount(int count) =>
      all.lastWhere((l) => count >= l.minDonations);

  /// The next level up, or null at the top.
  static DonorLevel? nextAfter(DonorLevel level) {
    final i = all.indexOf(level);
    return i + 1 < all.length ? all[i + 1] : null;
  }
}

/// The soonest confirmed appointment that hasn't happened yet.
AppointmentModel? nextAppointment(List<AppointmentModel> upcoming,
    {DateTime? now}) {
  final t = now ?? DateTime.now();
  final list = upcoming
      .where((a) =>
          a.status == AppointmentStatus.confirmed && a.dateTime.isAfter(t))
      .toList()
    ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
  return list.isEmpty ? null : list.first;
}

/// "Today", "Tomorrow" or "In 10 days".
String countdownLabel(DateTime when, {DateTime? now}) {
  final days = _day(when).difference(_day(now ?? DateTime.now())).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  return 'In $days days';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

String weekdayDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

String timeLabel(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
}
