import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../app/routes.dart';
import '../../auth/auth_provider.dart';
import '../appointment_model.dart';

class AppointmentDetailScreen extends StatefulWidget {
  const AppointmentDetailScreen({super.key});

  @override
  State<AppointmentDetailScreen> createState() =>
      _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends State<AppointmentDetailScreen> {
  // Set to true after a successful reschedule so the action buttons disappear.
  bool _rescheduled = false;

  /// The donor's Appointment Reminders switch (Profile). On when unknown.
  static bool _remindersOn(BuildContext context) {
    try {
      return Provider.of<AuthProvider>(context).user?.remindersOn ?? true;
    } on ProviderNotFoundException {
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    final appt =
        args?['appt'] as AppointmentModel? ??
        AppointmentModel.mockUpcoming.first;
    final from = args?['from'] as String? ?? 'home';

    final dateLabel =
        '${appt.dateTime.day} ${_monthFull(appt.dateTime.month)} ${appt.dateTime.year}';
    final weekday = _weekday(appt.dateTime.weekday);
    final timeLabel = _timeLabel(appt.dateTime);

    // Show action buttons only when confirmed, not yet rescheduled, and window is open.
    final showActions =
        appt.status == AppointmentStatus.confirmed && !_rescheduled;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Appointment Details'),
        // Context-aware back nav: from Home → go to Home; from Appointments tab → pop.
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () {
            if (from == 'home') {
              Navigator.pushNamedAndRemoveUntil(
                context,
                AppRoutes.home,
                (r) => false,
              );
            } else {
              Navigator.pop(context);
            }
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero date
            Column(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  size: 52,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  dateLabel,
                  style: AppTextStyles.displayMedium,
                  textAlign: TextAlign.center,
                ),
                Text(
                  '$weekday · $timeLabel',
                  style: AppTextStyles.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Chip(
                      _rescheduled ? 'Rescheduled' : appt.status.label,
                      _rescheduled
                          ? AppColors.infoLight
                          : _statusBg(appt.status),
                      _rescheduled ? AppColors.info : _statusFg(appt.status),
                    ),
                    const SizedBox(width: 6),
                    _Chip(
                      appt.donationType.label,
                      AppColors.infoLight,
                      AppColors.info,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Detail card
            Card(
              elevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  _DetailRow('Location', appt.centreName),
                  _DetailRow(
                    'Address',
                    appt.centreAddress.isEmpty
                        ? 'Jalan Tun Razak, KL'
                        : appt.centreAddress,
                  ),
                  _DetailRow('Donation Type', appt.donationType.label),
                  _DetailRow('Duration', '~45 minutes'),
                  _DetailRow(
                    'Blood Type',
                    appt.bloodGroup,
                    valueColor: AppColors.primary,
                  ),
                  _DetailRow(
                    'Reminder',
                    _remindersOn(context) ? '1 day before' : 'Off',
                    isLast: true,
                  ),
                ],
              ),
            ),
            if (showActions) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.successLight,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.successBorder),
                ),
                child: Column(
                  children: [
                    Text('Your check-in code', style: AppTextStyles.labelSmall),
                    const SizedBox(height: 4),
                    Text(
                      checkInCode(appt.id),
                      key: const Key('checkInCode'),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Show this at the centre desk',
                      style: AppTextStyles.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),

            // Map mock
            Container(
              height: 110,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.successLight, AppColors.successBorder],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.successBorder),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_hospital_rounded,
                      color: AppColors.success,
                      size: 28,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      appt.centreName,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.route),
              icon: const Icon(Icons.map_rounded),
              label: const Text('Get Directions'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
            ),

            if (showActions) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () async {
                  // Wait for reschedule screen to pop with a result.
                  // true = user confirmed reschedule; false/null = kept appointment.
                  final rescheduled = await Navigator.pushNamed(
                    context,
                    AppRoutes.reschedule,
                    arguments: appt,
                  );
                  if (rescheduled == true && mounted) {
                    setState(() => _rescheduled = true);
                  }
                },
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppColors.primary),
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Reschedule'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.cancelAppointment,
                  arguments: appt,
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFC62828)),
                  foregroundColor: AppColors.error,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Cancel Appointment'),
              ),
            ],

            // After reschedule: show a confirmation notice instead of the buttons.
            if (_rescheduled) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.infoLight,
                  border: Border.all(color: AppColors.infoBorder),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppColors.info,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Reschedule requested. You will receive a confirmation.',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.info,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  static Color _statusBg(AppointmentStatus s) {
    switch (s) {
      case AppointmentStatus.confirmed:
        return AppColors.infoLight;
      case AppointmentStatus.completed:
        return AppColors.successLight;
      case AppointmentStatus.cancelled:
        return AppColors.errorLight;
    }
  }

  static Color _statusFg(AppointmentStatus s) {
    switch (s) {
      case AppointmentStatus.confirmed:
        return AppColors.info;
      case AppointmentStatus.completed:
        return AppColors.success;
      case AppointmentStatus.cancelled:
        return AppColors.primary;
    }
  }

  static String _monthFull(int m) => [
    '',
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ][m];

  static String _weekday(int w) => [
    '',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ][w];

  static String _timeLabel(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour < 12 ? 'AM' : 'PM'}';
  }
}

extension on AppointmentStatus {
  String get label {
    switch (this) {
      case AppointmentStatus.confirmed:
        return 'Confirmed';
      case AppointmentStatus.completed:
        return 'Completed';
      case AppointmentStatus.cancelled:
        return 'Cancelled';
    }
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool isLast;
  const _DetailRow(
    this.label,
    this.value, {
    this.valueColor,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          Flexible(
            child: Text(
              value,
              style: AppTextStyles.labelMedium.copyWith(
                color: valueColor ?? AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color bg, fg;
  const _Chip(this.label, this.bg, this.fg);
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSmall.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
