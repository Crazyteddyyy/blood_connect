import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../app/routes.dart';
import '../../home/donor_progress.dart';
import '../appointment_feed.dart';
import '../appointment_model.dart';

class PastAppointmentDetailScreen extends StatelessWidget {
  const PastAppointmentDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appt =
        ModalRoute.of(context)!.settings.arguments as AppointmentModel? ??
        AppointmentModel.mockPast.first;

    final dateLabel =
        '${appt.dateTime.day} ${_monthFull(appt.dateTime.month)} ${appt.dateTime.year}';
    final weekday = _weekday(appt.dateTime.weekday);
    final timeLabel = _time12(appt.dateTime);
    // The next date comes from the donor's newest donation, not this one,
    // so it matches Home and Profile.
    final eligibility = EligibilityStatus(donationsOf(context));
    final next = eligibility.nextDate;
    final ready = eligibility.canDonate || next == null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Appointment Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero
            Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.successLight,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.successBorder,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    color: AppColors.success,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 12),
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.successLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Completed',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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
                  _DetailRow('Donation Type', appt.donationType.label),
                  _DetailRow(
                    'Amount',
                    '${AppointmentFeed.volumeFor(appt.donationType)} mL',
                  ),
                  _DetailRow(
                    'Blood Type',
                    appt.bloodGroup,
                    valueColor: AppColors.primary,
                  ),
                  _DetailRow(
                    'Next Eligible',
                    ready
                        ? 'Now eligible ✅'
                        : '${shortDate(next)} ${next.year}',
                    valueColor: ready ? AppColors.success : AppColors.warning,
                    isLast: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: () =>
                  Navigator.pushNamed(context, AppRoutes.bookAppointment),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
              child: const Text('Book Again'),
            ),
            const SizedBox(height: 10),
            TextButton(
              // If History is already below us, go back to it instead of
              // pushing a second copy (History → Detail → History → ...).
              onPressed: () {
                var found = false;
                Navigator.popUntil(context, (r) {
                  if (r.settings.name == AppRoutes.history) found = true;
                  return found || r.isFirst;
                });
                if (!found) Navigator.pushNamed(context, AppRoutes.history);
              },
              child: Text(
                'View in History',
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

  static String _time12(DateTime dt) {
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m ${dt.hour < 12 ? 'AM' : 'PM'}';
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
          Text(
            value,
            style: AppTextStyles.labelMedium.copyWith(
              color: valueColor ?? AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
