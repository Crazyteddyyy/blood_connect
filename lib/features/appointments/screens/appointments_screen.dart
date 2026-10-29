import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../app/routes.dart';
import '../appointment_model.dart';

class AppointmentsScreen extends StatelessWidget {
  const AppointmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final upcoming = AppointmentModel.mockUpcoming;
    final past = AppointmentModel.mockPast;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Appointments')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: ElevatedButton.icon(
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.bookAppointment),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Book New Appointment'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
            ),
          ),
          _SectionHeader('Upcoming'),
          if (upcoming.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text('No upcoming appointments.',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          else
            ...upcoming.map((a) => _AppointmentRow(
                  appt: a,
                  onTap: () => Navigator.pushNamed(
                    context,
                    AppRoutes.appointmentDetail,
                    arguments: {'appt': a, 'from': 'appointments'},
                  ),
                )),
          _SectionHeader('Past'),
          if (past.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text('No past appointments.',
                  style: TextStyle(color: AppColors.textSecondary)),
            )
          else
            ...past.map((a) => _AppointmentRow(
                  appt: a,
                  onTap: () => Navigator.pushNamed(
                    context,
                    AppRoutes.pastAppointmentDetail,
                    arguments: a,
                  ),
                )),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Text(
        text.toUpperCase(),
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.textMuted,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AppointmentRow extends StatelessWidget {
  final AppointmentModel appt;
  final VoidCallback onTap;
  const _AppointmentRow({required this.appt, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final day = appt.dateTime.day.toString();
    final month = _monthAbbr(appt.dateTime.month);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            // Date block
            SizedBox(
              width: 36,
              child: Column(
                children: [
                  Text(day,
                      style: AppTextStyles.headlineLarge
                          .copyWith(color: AppColors.primary, height: 1)),
                  Text(month,
                      style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5)),
                ],
              ),
            ),
            const SizedBox(width: 14),
            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(appt.centreName, style: AppTextStyles.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    '${_timeLabel(appt.dateTime)} · ${appt.donationType.label}',
                    style: AppTextStyles.bodySmall,
                  ),
                ],
              ),
            ),
            _StatusBadge(appt.status),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textMuted, size: 20),
          ],
        ),
      ),
    );
  }

  static String _monthAbbr(int m) =>
      ['', 'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
       'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'][m];

  static String _timeLabel(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour < 12 ? 'AM' : 'PM';
    return '$h:$m $suffix';
  }
}

class _StatusBadge extends StatelessWidget {
  final AppointmentStatus status;
  const _StatusBadge(this.status);

  @override
  Widget build(BuildContext context) {
    Color bg, fg;
    String label;
    switch (status) {
      case AppointmentStatus.confirmed:
        bg = AppColors.infoLight;
        fg = AppColors.info;
        label = 'Confirmed';
      case AppointmentStatus.completed:
        bg = AppColors.successLight;
        fg = AppColors.success;
        label = 'Done';
      case AppointmentStatus.cancelled:
        bg = AppColors.errorLight;
        fg = AppColors.primary;
        label = 'Cancelled';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label,
          style: AppTextStyles.labelSmall
              .copyWith(color: fg, fontWeight: FontWeight.w700)),
    );
  }
}
