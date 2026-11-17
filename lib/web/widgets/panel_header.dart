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
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF1F1), Color(0xFFFFE3E3)],
        ),
        border: Border.all(color: AppColors.errorBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}
