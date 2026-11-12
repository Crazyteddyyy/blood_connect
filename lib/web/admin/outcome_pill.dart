import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_models.dart';

/// Confirmed / Completed / No-show / Cancelled, coloured.
class AppointmentOutcomePill extends StatelessWidget {
  final AppointmentOutcome status;
  const AppointmentOutcomePill(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (status) {
      AppointmentOutcome.confirmed => (AppColors.info, AppColors.infoLight),
      AppointmentOutcome.completed =>
        (AppColors.success, AppColors.successLight),
      AppointmentOutcome.noShow => (AppColors.warning, AppColors.warningLight),
      AppointmentOutcome.cancelled =>
        (AppColors.textSecondary, AppColors.background),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(status.label,
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}
