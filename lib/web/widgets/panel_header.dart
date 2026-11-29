import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The soft red strip at the top of a detail panel: blood type, name and the
/// close button sit on it.
class PanelHeader extends StatelessWidget {
  final Widget child;
  const PanelHeader({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.tableHeader, AppColors.errorLight],
        ),
        border: Border.all(color: AppColors.errorBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}
