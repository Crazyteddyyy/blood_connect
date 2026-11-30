import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../home/donor_progress.dart';
import '../../map/centre_model.dart';
import '../appointment_feed.dart';
import '../appointment_model.dart';

const _font = 'Inter';

/// The Appointments tab. No back button: the bottom nav is the way out.
class AppointmentsScreen extends StatelessWidget {
  /// Tests pass their own lists. The app uses the mock data.
  final List<AppointmentModel>? upcoming;
  final List<AppointmentModel>? past;

  const AppointmentsScreen({super.key, this.upcoming, this.past});

  @override
  Widget build(BuildContext context) {
    final feed = appointmentFeedOf(context, listen: true);
    if (feed != null && !feed.loaded && upcoming == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Appointments'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final up =
        (upcoming ?? feed?.upcoming ?? AppointmentModel.mockUpcoming)
            .where((a) => a.status == AppointmentStatus.confirmed)
            .toList()
          ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final done = (past ?? feed?.past ?? AppointmentModel.mockPast).toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final next = up.isEmpty ? null : up.first;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.surface,
        centerTitle: false,
        title: Text(
          'Appointments',
          style: TextStyle(
            fontFamily: _font,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (next == null) ...[
            const _EmptyUpcoming(),
          ] else ...[
            _NextUpCard(appt: next),
            const SizedBox(height: 16),
            const _GetReadyCard(),
            const SizedBox(height: 12),
            const _BookTile(),
            if (up.length > 1) ...[
              const _Header(title: 'Also Booked'),
              for (final a in up.skip(1)) _ApptCard(appt: a, upcoming: true),
            ],
          ],
          _Header(
            title: 'Past',
            trailing: done.isEmpty
                ? null
                : TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, AppRoutes.history),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('See history'),
                  ),
          ),
          if (done.isEmpty)
            const _Note('Your past appointments will show here.')
          else
            for (final a in done) _ApptCard(appt: a, upcoming: false),
        ],
      ),
    );
  }
}

// ─── Next appointment: the big red card ──────────────────────────────────────

class _NextUpCard extends StatelessWidget {
  final AppointmentModel appt;
  const _NextUpCard({required this.appt});

  @override
  Widget build(BuildContext context) {
    final a = appt;
    final deadline = a.dateTime.subtract(const Duration(hours: 48));
    final centreId = CentreModel.mock
        .where((c) => c.name == a.centreName)
        .firstOrNull
        ?.id;

    void openDetail() => Navigator.pushNamed(
      context,
      AppRoutes.appointmentDetail,
      arguments: {'appt': a, 'from': 'appointments'},
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _GlassPill(text: 'NEXT DONATION'),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule, size: 13, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Text(
                      countdownLabel(a.dateTime),
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _DateTile(date: a.dateTime),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.centreName,
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${weekdayDate(a.dateTime)} · ${timeLabel(a.dateTime)}',
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      a.centreAddress,
                      style: const TextStyle(
                        fontFamily: _font,
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _GlassPill(text: a.donationType.label, icon: Icons.water_drop),
              _GlassPill(text: 'Blood type ${a.bloodGroup}'),
            ],
          ),
          const SizedBox(height: 14),
          // The 48-hour rule, said up front so it's never a surprise.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  a.canModify ? Icons.edit_calendar : Icons.lock_outline,
                  size: 16,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    a.canModify
                        ? 'You can change or cancel until '
                              '${weekdayDate(deadline)}, ${timeLabel(deadline)}'
                        : 'Less than 48 hours to go. Changes are closed.',
                    style: const TextStyle(
                      fontFamily: _font,
                      fontSize: 12,
                      color: Colors.white,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: FilledButton(
                    onPressed: openDetail,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: _font,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: const Text('View Details'),
                  ),
                ),
              ),
              if (centreId != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.directions,
                        arguments: centreId,
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white70),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: _font,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.directions, size: 18),
                      label: const Text('Directions'),
                    ),
                  ),
                ),
              ],
            ],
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
      width: 60,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            month,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
              letterSpacing: 0.5,
            ),
          ),
          Text(
            '${date.day}',
            style: TextStyle(
              fontFamily: _font,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  final String text;
  final IconData? icon;
  const _GlassPill({required this.text, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: const TextStyle(
              fontFamily: _font,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Get ready: a tap-to-tick checklist before the visit ─────────────────────

class _GetReadyCard extends StatefulWidget {
  const _GetReadyCard();

  @override
  State<_GetReadyCard> createState() => _GetReadyCardState();
}

class _GetReadyCardState extends State<_GetReadyCard> {
  static const _items = [
    (Icons.water_drop_outlined, 'Drink plenty of water'),
    (Icons.restaurant_outlined, 'Eat a good meal before you go'),
    (Icons.bedtime_outlined, 'Sleep well the night before'),
    (Icons.badge_outlined, 'Bring your IC'),
  ];

  // In memory only, like the rest of the mock app.
  final _done = <int>{};

  @override
  Widget build(BuildContext context) {
    final count = _done.length;
    final allDone = count == _items.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: allDone ? AppColors.successBorder : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                allDone ? "You're all set! 💪" : 'Get ready',
                style: TextStyle(
                  fontFamily: _font,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: allDone ? AppColors.success : AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Text(
                '$count of ${_items.length} done',
                style: TextStyle(
                  fontFamily: _font,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: count / _items.length,
              minHeight: 6,
              backgroundColor: AppColors.divider,
              valueColor: AlwaysStoppedAnimation(AppColors.success),
            ),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < _items.length; i++)
            _CheckRow(
              icon: _items[i].$1,
              label: _items[i].$2,
              done: _done.contains(i),
              onTap: () => setState(
                () => _done.contains(i) ? _done.remove(i) : _done.add(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool done;
  final VoidCallback onTap;

  const _CheckRow({
    required this.icon,
    required this.label,
    required this.done,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: done ? AppColors.successLight : AppColors.infoLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 18,
                color: done ? AppColors.success : AppColors.info,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: _font,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: done ? AppColors.textSecondary : AppColors.textPrimary,
                  decoration: done ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                done ? Icons.check_circle : Icons.radio_button_unchecked,
                key: ValueKey(done),
                color: done ? AppColors.success : AppColors.textHint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Book a new one ──────────────────────────────────────────────────────────

class _BookTile extends StatelessWidget {
  const _BookTile();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.errorLight,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pushNamed(context, AppRoutes.bookAppointment),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.errorBorder),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primary,
                child: Icon(Icons.add_rounded, color: Colors.white),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Book New Appointment',
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      'Pick a centre, date and time',
                      style: TextStyle(
                        fontFamily: _font,
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyUpcoming extends StatelessWidget {
  const _EmptyUpcoming();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.errorLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.event_available,
              size: 34,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No upcoming appointment',
            style: TextStyle(
              fontFamily: _font,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'One donation can save up to 3 lives.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.bookAppointment),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontFamily: _font,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Book Appointment'),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── List cards ──────────────────────────────────────────────────────────────

class _ApptCard extends StatelessWidget {
  final AppointmentModel appt;
  final bool upcoming;
  const _ApptCard({required this.appt, required this.upcoming});

  /// Same colours as the History timeline.
  static Color _typeColor(DonationType t) => switch (t) {
    DonationType.wholeBlood => AppColors.primary,
    DonationType.platelets => AppColors.info,
    DonationType.plasma => AppColors.warning,
  };

  @override
  Widget build(BuildContext context) {
    final a = appt;
    final color = _typeColor(a.donationType);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => upcoming
              ? Navigator.pushNamed(
                  context,
                  AppRoutes.appointmentDetail,
                  arguments: {'appt': a, 'from': 'appointments'},
                )
              : Navigator.pushNamed(
                  context,
                  AppRoutes.pastAppointmentDetail,
                  arguments: a,
                ),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.water_drop, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.centreName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: _font,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${weekdayDate(a.dateTime)} ${a.dateTime.year} · '
                        '${timeLabel(a.dateTime)}',
                        style: TextStyle(
                          fontFamily: _font,
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        a.donationType.label,
                        style: TextStyle(
                          fontFamily: _font,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusBadge(a.status),
                Icon(Icons.chevron_right, color: AppColors.textHint),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final AppointmentStatus status;
  const _StatusBadge(this.status);

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label, icon) = switch (status) {
      AppointmentStatus.confirmed => (
        AppColors.infoLight,
        AppColors.info,
        'Booked',
        Icons.event,
      ),
      AppointmentStatus.completed => (
        AppColors.successLight,
        AppColors.success,
        'Done',
        Icons.check,
      ),
      AppointmentStatus.cancelled => (
        AppColors.errorLight,
        AppColors.primary,
        'Cancelled',
        Icons.close,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const _Header({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 8),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: _font,
          fontSize: 13,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
