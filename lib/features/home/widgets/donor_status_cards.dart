import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../appointments/appointment_model.dart';
import '../donor_progress.dart';

const _font = 'Inter';

BoxDecoration _cardBox() => BoxDecoration(
  color: AppColors.surface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: AppColors.border),
);

// ─── Next appointment ─────────────────────────────────────────────────────────

/// Shows the soonest booked appointment, or a "Book one" prompt.
class NextAppointmentCard extends StatelessWidget {
  final AppointmentModel? appointment;

  const NextAppointmentCard({super.key, required this.appointment});

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    if (a == null) return _empty(context);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        // 'from' other than 'home' makes the detail screen just pop back here.
        onTap: () => Navigator.pushNamed(
          context,
          AppConstants.routeAppointmentDetail,
          arguments: {'appt': a, 'from': 'home-card'},
        ),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: _cardBox(),
          child: Row(
            children: [
              _DateTile(date: a.dateTime),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Next Appointment',
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      a.centreName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${weekdayDate(a.dateTime)} · ${timeLabel(a.dateTime)}',
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _Pill(
                      text: countdownLabel(a.dateTime),
                      fg: AppColors.info,
                      bg: AppColors.infoLight,
                      icon: Icons.schedule,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textHint),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardBox(),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.infoLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.event_available, color: AppColors.info),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No upcoming appointment',
                  style: TextStyle(
                    fontFamily: _font,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Pick a time that suits you.',
                  style: TextStyle(
                    fontFamily: _font,
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pushNamed(context, AppConstants.routeBookAppointment),
            style: TextButton.styleFrom(minimumSize: const Size(0, 36)),
            child: const Text('Book'),
          ),
        ],
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  final DateTime date;
  const _DateTile({required this.date});

  @override
  Widget build(BuildContext context) {
    final month = shortDate(date).split(' ').last.toUpperCase();
    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            month,
            style: const TextStyle(
              fontFamily: _font,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white70,
              letterSpacing: 0.5,
            ),
          ),
          Text(
            '${date.day}',
            style: const TextStyle(
              fontFamily: _font,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Eligibility countdown ────────────────────────────────────────────────────

/// A ring that fills up as the rest days pass after a donation.
class EligibilityCard extends StatelessWidget {
  final EligibilityStatus status;

  /// Hides the Book button when the user already has a booking.
  final bool hasBooking;

  const EligibilityCard({
    super.key,
    required this.status,
    required this.hasBooking,
  });

  @override
  Widget build(BuildContext context) {
    final ready = status.canDonate;
    final color = ready ? AppColors.success : AppColors.primary;
    final last = status.last;

    final title = ready
        ? 'You can donate now! 🎉'
        : 'You can donate again on ${shortDate(status.nextDate!)}';
    final sub = last == null
        ? 'Make your first donation and start saving lives.'
        : 'Last donation: ${shortDate(last.dateTime)} · ${last.donationType.label}'
              ' (${status.daysSinceLast} days ago)';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardBox(),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: status.progress,
                  strokeWidth: 7,
                  strokeCap: StrokeCap.round,
                  backgroundColor: AppColors.divider,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
                Center(
                  child: ready
                      ? Icon(Icons.check_rounded, color: color, size: 34)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${status.daysLeft}',
                              style: TextStyle(
                                fontFamily: _font,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: color,
                                height: 1,
                              ),
                            ),
                            Text(
                              status.daysLeft == 1 ? 'day' : 'days',
                              style: const TextStyle(
                                fontFamily: _font,
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: _font,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  style: const TextStyle(
                    fontFamily: _font,
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
                if (ready && !hasBooking) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 34,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppConstants.routeBookAppointment,
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: AppColors.success,
                        textStyle: const TextStyle(
                          fontFamily: _font,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Book a donation'),
                    ),
                  ),
                ],
                if (!ready && !hasBooking) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 34,
                    child: OutlinedButton.icon(
                      key: const Key('bookForReadyDay'),
                      // The booking screen opens on that day.
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppConstants.routeBookAppointment,
                        arguments: status.nextDate,
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        textStyle: const TextStyle(
                          fontFamily: _font,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      icon: const Icon(Icons.event_available, size: 16),
                      label: Text('Book for ${shortDate(status.nextDate!)}'),
                    ),
                  ),
                ],
                if (ready && hasBooking) ...[
                  const SizedBox(height: 8),
                  const _Pill(
                    text: "You're booked in",
                    fg: AppColors.success,
                    bg: AppColors.successLight,
                    icon: Icons.check_circle_outline,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Donor badge ──────────────────────────────────────────────────────────────

/// Shows the donor's level and how far it is to the next one.
/// Tap to see every level.
class DonorBadgeCard extends StatelessWidget {
  final int donations;

  const DonorBadgeCard({super.key, required this.donations});

  @override
  Widget build(BuildContext context) {
    final level = DonorLevel.forCount(donations);
    final next = DonorLevel.nextAfter(level);
    final toGo = next == null ? 0 : next.minDonations - donations;
    final progress = next == null
        ? 1.0
        : (donations - level.minDonations) /
              (next.minDonations - level.minDonations);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showLevels(context, level),
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: _cardBox(),
          child: Row(
            children: [
              _Medal(level: level, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      level.name.endsWith('Donor')
                          ? level.name
                          : '${level.name} Donor',
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: level.color,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: AppColors.divider,
                        valueColor: AlwaysStoppedAnimation(
                          next?.color ?? level.color,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      next == null
                          ? 'Top level reached. Thank you, hero! 💪'
                          : '$toGo more ${toGo == 1 ? 'donation' : 'donations'} to reach ${next.name}',
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.info_outline,
                size: 18,
                color: AppColors.textHint,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLevels(BuildContext context, DonorLevel current) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Donor Levels',
                style: TextStyle(
                  fontFamily: _font,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Every donation moves you up a level.',
                style: TextStyle(
                  fontFamily: _font,
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              for (final l in DonorLevel.all.skip(1))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _Medal(level: l, size: 40),
                  title: Text(
                    l.name,
                    style: TextStyle(
                      fontFamily: _font,
                      fontWeight: FontWeight.w600,
                      color: l.color,
                    ),
                  ),
                  subtitle: Text(
                    '${l.minDonations}+ ${l.minDonations == 1 ? 'donation' : 'donations'}',
                    style: const TextStyle(fontFamily: _font, fontSize: 12),
                  ),
                  trailing: l == current
                      ? const _Pill(
                          text: 'You',
                          fg: AppColors.primary,
                          bg: AppColors.errorLight,
                        )
                      : donations >= l.minDonations
                      ? const Icon(Icons.check_circle, color: AppColors.success)
                      : const Icon(
                          Icons.lock_outline,
                          color: AppColors.textHint,
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Medal extends StatelessWidget {
  final DonorLevel level;
  final double size;
  const _Medal({required this.level, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: level.light,
        shape: BoxShape.circle,
        border: Border.all(color: level.color, width: 2),
      ),
      child: Icon(
        Icons.workspace_premium,
        color: level.color,
        size: size * 0.55,
      ),
    );
  }
}

// ─── Shared ───────────────────────────────────────────────────────────────────

class _Pill extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  final IconData? icon;

  const _Pill({
    required this.text,
    required this.fg,
    required this.bg,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
