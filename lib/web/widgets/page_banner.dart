import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The colored top of a page, like the hero cards in the phone app: a red
/// gradient, a round icon, and the page's title and buttons in white.
///
/// Put the page's usual heading row inside [child]. Text, filled buttons and
/// outlined buttons in there turn white-on-red.
class PageBanner extends StatelessWidget {
  final IconData icon;
  final Widget child;

  const PageBanner({super.key, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const minSize = WidgetStatePropertyAll(Size(64, 40));
    final onRed = theme.copyWith(
      textTheme: theme.textTheme.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      filledButtonTheme: const FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: minSize,
          backgroundColor: WidgetStatePropertyAll(Colors.white),
          foregroundColor: WidgetStatePropertyAll(AppColors.primary),
        ),
      ),
      outlinedButtonTheme: const OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: minSize,
          foregroundColor: WidgetStatePropertyAll(Colors.white),
          side: WidgetStatePropertyAll(BorderSide(color: Colors.white70)),
        ),
      ),
      textButtonTheme: const TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: minSize,
          foregroundColor: WidgetStatePropertyAll(Colors.white),
        ),
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Theme(
        data: onRed,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
