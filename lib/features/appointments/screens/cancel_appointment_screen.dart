import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../appointment_feed.dart';
import '../appointment_model.dart';

class CancelAppointmentScreen extends StatefulWidget {
  const CancelAppointmentScreen({super.key});

  @override
  State<CancelAppointmentScreen> createState() =>
      _CancelAppointmentScreenState();
}

class _CancelAppointmentScreenState extends State<CancelAppointmentScreen> {
  static const _reasons = [
    'Select a reason…',
    'Feeling unwell',
    'Schedule conflict',
    'Emergency',
    'Other',
  ];

  String _reason = 'Select a reason…';

  bool _busy = false;

  /// Saves the cancellation, then goes back past the Detail screen.
  Future<void> _confirm(AppointmentModel appt) async {
    final feed = appointmentFeedOf(context);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (feed != null) {
      setState(() => _busy = true);
      final ok = await feed.cancel(appt.id);
      if (!mounted) return;
      setState(() => _busy = false);
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(content: Text(feed.error ?? 'Could not cancel.')),
        );
        return;
      }
    }
    nav.pop(); // cancel screen
    nav.pop(); // appointment detail
  }

  @override
  Widget build(BuildContext context) {
    final appt =
        ModalRoute.of(context)!.settings.arguments as AppointmentModel? ??
        AppointmentModel.mockUpcoming.first;

    final dateLabel =
        '${appt.dateTime.day} ${_monthShort(appt.dateTime.month)} ${appt.dateTime.year}';
    final timeLabel = _time12(appt.dateTime);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Cancel Appointment')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Icon + heading
            const SizedBox(height: 8),
            const Center(
              child: Icon(
                Icons.warning_amber_rounded,
                size: 56,
                color: Color(0xFFE65100),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Cancel this appointment?',
              style: AppTextStyles.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '${appt.centreName} · $dateLabel · $timeLabel',
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),

            // 48h policy
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                border: Border.all(color: AppColors.errorBorder),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.block_rounded, color: AppColors.primary, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '48-Hour Policy',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Cancellations within 48 hours of the appointment are not permitted. '
                          'After cancellation, the slot is freed for another donor.',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Reason
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'REASON FOR CANCELLATION',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.textSecondary,
                  letterSpacing: 0.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            DropdownButtonFormField<String>(
              initialValue: _reason,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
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
              ),
              items: _reasons
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (v) => setState(() => _reason = v!),
            ),
            const SizedBox(height: 24),

            // Cancel button — pop twice: cancel screen → detail screen → back in tab
            OutlinedButton(
              onPressed: (_reason.startsWith('Select a reason') || _busy)
                  ? null
                  : () => _confirm(appt),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFC62828)),
                foregroundColor: AppColors.error,
                disabledForegroundColor: AppColors.error.withValues(alpha: 0.4),
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
              child: const Text('Yes, Cancel Appointment'),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: AppTextStyles.labelLarge,
              ),
              child: const Text('Keep My Appointment'),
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
