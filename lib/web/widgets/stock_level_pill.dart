import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/hospital/hospital_models.dart';

/// "Good", "Low" or "Critical" for a blood type's stock.
class StockLevelPill extends StatelessWidget {
  final StockLevel level;
  const StockLevelPill(this.level, {super.key});

  @override
  Widget build(BuildContext context) {
    final (text, fg, bg) = switch (level) {
      StockLevel.good => ('Good', AppColors.success, AppColors.successLight),
      StockLevel.low => ('Low', AppColors.warning, AppColors.warningLight),
      StockLevel.critical => (
          'Critical',
          AppColors.error,
          AppColors.errorLight
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(text,
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}
