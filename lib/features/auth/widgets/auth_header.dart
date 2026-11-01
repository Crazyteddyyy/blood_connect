import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// The red Blood Connect header shared by Splash and Login.
///
/// [progress] 0 = full red splash (title centred, slogan).
/// [progress] 1 = red band across the top (title left, "Welcome back!").
/// Splash draws it at 0 and Login animates it 0 -> 1, so the hand-over
/// between the two screens is seamless.
class AuthHeader extends StatelessWidget {
  final double progress;
  final double height;
  final double topPadding;
  final double titleOpacity;

  static const String slogan = 'Give blood. Save lives.';
  static const String welcome = 'Welcome back! Log in to continue.';

  const AuthHeader({
    super.key,
    required this.progress,
    required this.height,
    this.topPadding = 0,
    this.titleOpacity = 1,
  });

  @override
  Widget build(BuildContext context) {
    final t = progress.clamp(0.0, 1.0);
    // Slogan fades out, welcome line fades in, in the middle of the move.
    final swap = const Interval(0.25, 0.6).transform(t);
    // Text goes from centred to left-aligned.
    final x = lerpDouble(0, -1, Curves.easeInOut.transform(t))!;

    return Container(
      height: height,
      width: double.infinity,
      color: AppColors.primary,
      padding: EdgeInsets.fromLTRB(28, topPadding, 28, 0),
      child: Align(
        alignment: Alignment(x, 0),
        child: Opacity(
          opacity: titleOpacity,
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment(x, 0),
                  child: Text(
                    'BLOOD CONNECT',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: lerpDouble(26, 22, t),
                      fontWeight: FontWeight.w600,
                      letterSpacing: 5,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Stack(
                  alignment: Alignment(x, 0),
                  children: [
                    Opacity(opacity: 1 - swap, child: _line(slogan)),
                    Opacity(opacity: swap, child: _line(welcome)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(String text) => Text(
        text,
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: Color(0xE6FFFFFF),
        ),
      );
}
