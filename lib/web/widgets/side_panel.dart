import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Slides a panel in from the right, over the page, with a dim backdrop.
/// Tap outside it, or the close button inside, to dismiss.
Future<void> showSidePanel(BuildContext context, Widget child,
        {double width = 420}) =>
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black38,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: AppColors.surface,
          elevation: 8,
          child: SizedBox(width: width, height: double.infinity, child: child),
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        if (MediaQuery.disableAnimationsOf(context)) return child;
        return SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
              CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: child,
        );
      },
    );
