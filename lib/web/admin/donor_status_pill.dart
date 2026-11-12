import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_models.dart';

/// Eligible / Resting / Outside age range / Disabled, coloured.
class DonorStatusPill extends StatelessWidget {
  final DonorStatus status;
  const DonorStatusPill(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (status) {
      DonorStatus.eligible => (AppColors.success, AppColors.successLight),
      DonorStatus.resting => (AppColors.warning, AppColors.warningLight),
      DonorStatus.ageOut => (AppColors.warning, AppColors.warningLight),
      DonorStatus.disabled => (AppColors.textSecondary, AppColors.background),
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
