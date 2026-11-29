import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/theme_controller.dart';

/// Three buttons: follow the phone, light, or dark. Shows nothing when the app
/// has no [ThemeController] (some tests).
class ThemeModePicker extends StatelessWidget {
  const ThemeModePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeController controller;
    try {
      controller = Provider.of<ThemeController>(context);
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    return SegmentedButton<ThemeMode>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.errorLight,
        selectedForegroundColor: AppColors.primary,
      ),
      segments: const [
        ButtonSegment(
          value: ThemeMode.system,
          icon: Icon(Icons.brightness_auto_outlined, size: 18),
          label: Text('Auto'),
        ),
        ButtonSegment(
          value: ThemeMode.light,
          icon: Icon(Icons.light_mode_outlined, size: 18),
          label: Text('Light'),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          icon: Icon(Icons.dark_mode_outlined, size: 18),
          label: Text('Dark'),
        ),
      ],
      selected: {controller.mode},
      onSelectionChanged: (s) => controller.setMode(s.first),
    );
  }
}
