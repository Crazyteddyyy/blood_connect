import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../appointment_feed.dart';
import '../appointment_model.dart';
import '../widgets/slot_time_picker.dart';

class RescheduleScreen extends StatefulWidget {
  const RescheduleScreen({super.key});

  @override
  State<RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends State<RescheduleScreen> {
  static const _reasons = [
    'Select a reason…',
    'Schedule conflict',
    'Feeling unwell',
    'Travel',
    'Other',
  ];

  DateTime _newDate = DateTime.now().add(const Duration(days: 14));
  String _time = '10:00 AM';
  bool _busy = false;

  /// True when every time on the picked day is full.
  bool _dayFull = false;

  /// Saves the new day and time, then closes with true (see the Detail
  /// screen). With no feed (tests, offline) nothing is saved.
  Future<void> _confirm(AppointmentModel appt) async {
    final feed = appointmentFeedOf(context);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (feed != null) {
      setState(() => _busy = true);
      final ok = await feed.reschedule(appt.id, atTime(_newDate, _time));
      if (!mounted) return;
      setState(() => _busy = false);
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(content: Text(feed.error ?? 'Could not reschedule.')),
        );
        return;
      }
    }
    nav.pop(true);
  }

  String _reason = 'Select a reason…';

  @override
  Widget build(BuildContext context) {
    final appt =
        ModalRoute.of(context)!.settings.arguments as AppointmentModel? ??
        AppointmentModel.mockUpcoming.first;

    // If within 48h of the appointment, show the blocked state — no form.
    if (!appt.canModify) {
      return _BlockedView(appt: appt);
    }

    final hoursLeft = appt.dateTime.difference(DateTime.now()).inHours;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Reschedule')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 48h policy info
            _NoticeCard(
              icon: Icons.info_outline_rounded,
              color: AppColors.warning,
              bg: AppColors.warningLight,
              border: AppColors.warningBorder,
              title: '48-Hour Policy',
              body:
                  'Rescheduling closes 48h before your appointment. '
                  'You have $hoursLeft hours left to reschedule.',
            ),
            const SizedBox(height: 16),

            _FormLabel('NEW DATE'),
            GestureDetector(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_newDate.day} ${_monthFull(_newDate.month)} ${_newDate.year}',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                    Icon(
                      Icons.calendar_today_outlined,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            _FormLabel('NEW TIME'),
            SlotTimePicker(
              centreId: appt.centreId,
              day: _newDate,
              times: bookingTimes,
              value: _time,
              decoration: _inputDeco(),
              onChanged: (v) => setState(() => _time = v),
              onDayFull: (full) => setState(() => _dayFull = full),
            ),
            const SizedBox(height: 14),

            _FormLabel('REASON (OPTIONAL)'),
            DropdownButtonFormField<String>(
              initialValue: _reason,
              decoration: _inputDeco(),
              items: _reasons
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (v) => setState(() => _reason = v!),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              // Pop with true so AppointmentDetailScreen knows rescheduling happened
              // and can hide the Reschedule button.
              onPressed: (_busy || _dayFull) ? null : () => _confirm(appt),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
              child: const Text('Confirm Reschedule'),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                'Keep My Appointment',
                style: AppTextStyles.labelLarge.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _newDate,
      firstDate: DateTime.now().add(const Duration(days: 3)),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked != null) setState(() => _newDate = picked);
  }

  InputDecoration _inputDeco() => InputDecoration(
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: AppColors.primary, width: 1.5),
    ),
  );

  static String _monthFull(int m) => [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][m];
}

// ── Blocked state: shown when within 48h ─────────────────────────────────────
class _BlockedView extends StatelessWidget {
  final AppointmentModel appt;
  const _BlockedView({required this.appt});

  @override
  Widget build(BuildContext context) {
    final deadline = appt.dateTime.subtract(const Duration(hours: 48));
    final deadlineLabel =
        '${deadline.day} ${_monthShort(deadline.month)} at ${_time12(deadline)}';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Reschedule')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: Icon(
                Icons.lock_clock_rounded,
                size: 56,
                color: Color(0xFFE65100),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Rescheduling Closed',
              style: AppTextStyles.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'The 48-hour window to reschedule this appointment has passed.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                border: Border.all(color: AppColors.errorBorder),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _InfoRow(
                    'Appointment',
                    '${appt.dateTime.day} ${_monthShort(appt.dateTime.month)} · ${_time12(appt.dateTime)}',
                  ),
                  const Divider(height: 16),
                  _InfoRow('Reschedule deadline was', deadlineLabel),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, false),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
              child: const Text('Go Back'),
            ),
          ],
        ),
      ),
    );
  }

  static String _time12(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour < 12 ? 'AM' : 'PM'}';
  }

  static String _monthShort(int m) => [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][m];
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _FormLabel extends StatelessWidget {
  final String text;
  const _FormLabel(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: AppTextStyles.labelSmall.copyWith(
        color: AppColors.textSecondary,
        letterSpacing: 0.3,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _NoticeCard extends StatelessWidget {
  final IconData icon;
  final Color color, bg, border;
  final String title, body;
  const _NoticeCard({
    required this.icon,
    required this.color,
    required this.bg,
    required this.border,
    required this.title,
    required this.body,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
