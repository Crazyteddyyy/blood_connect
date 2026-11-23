import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../home/donor_progress.dart';
import '../health_check.dart';

/// Shows the health questions before a booking.
/// True when the donor can go on, false when they should wait or backed out.
Future<bool> showHealthCheck(BuildContext context, {DateTime? now}) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => HealthCheckDialog(now: now),
  );
  return ok == true;
}

class HealthCheckDialog extends StatefulWidget {
  /// Tests set the day. The app uses today.
  final DateTime? now;
  const HealthCheckDialog({super.key, this.now});

  @override
  State<HealthCheckDialog> createState() => _HealthCheckDialogState();
}

class _HealthCheckDialogState extends State<HealthCheckDialog> {
  final _yes = <String>{};
  HealthResult? _blocked;

  void _continue() {
    final result = HealthCheck.evaluate(_yes, widget.now ?? DateTime.now());
    if (result.ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _blocked = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _blocked;
    return AlertDialog(
      title: Text(blocked == null ? 'Quick health check' : 'Please wait a little'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: blocked == null ? _questions() : _result(blocked),
        ),
      ),
      actions: blocked == null
          ? [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: _continue,
                child: const Text('Continue'),
              ),
            ]
          : [
              TextButton(
                onPressed: () => setState(() => _blocked = null),
                child: const Text('Change my answers'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Close'),
              ),
            ],
    );
  }

  Widget _questions() => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Answer honestly. It keeps you and the patient safe. '
            'The centre staff make the final call.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          for (final q in HealthCheck.questions)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(q.text, style: const TextStyle(fontSize: 14)),
              subtitle: Text(
                _yes.contains(q.id) ? 'Yes' : 'No',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _yes.contains(q.id)
                      ? AppColors.error
                      : AppColors.textSecondary,
                ),
              ),
              value: _yes.contains(q.id),
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.error,
              onChanged: (v) => setState(() {
                v ? _yes.add(q.id) : _yes.remove(q.id);
              }),
            ),
        ],
      );

  Widget _result(HealthResult r) {
    final again = r.tryAgainOn!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.warningLight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.warningBorder),
          ),
          child: Text(
            'You can try again on ${shortDate(again)} ${again.year}.',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 12),
        for (final q in r.reasons)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline,
                    size: 18, color: AppColors.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${q.hint} (about ${q.waitDays} days)'),
                ),
              ],
            ),
          ),
        const Text(
          'Thank you for checking first. Your booking was not made.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
