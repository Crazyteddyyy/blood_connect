import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Round white sign-in button holding a brand logo.
class SocialButton extends StatelessWidget {
  final String label;
  final Widget child;
  final VoidCallback onTap;

  const SocialButton({
    super.key,
    required this.label,
    required this.child,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Continue with $label',
      child: Material(
        color: AppColors.surface,
        shape: const CircleBorder(
          side: BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 56,
            height: 56,
            child: Center(child: ExcludeSemantics(child: child)),
          ),
        ),
      ),
    );
  }
}

/// The four-colour Google "G", drawn so no image or package is needed.
class GoogleLogo extends StatelessWidget {
  final double size;
  const GoogleLogo({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GooglePainter());
}

class _GooglePainter extends CustomPainter {
  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.2;
    final rect = Rect.fromCircle(
      center: Offset(s / 2, s / 2),
      radius: (s - stroke) / 2,
    );
    double rad(double deg) => deg * math.pi / 180;
    Paint pen(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    // Angles go clockwise from 3 o'clock. The gap is at the top right.
    canvas.drawArc(rect, rad(-140), rad(100), false, pen(_red));
    canvas.drawArc(rect, rad(150), rad(70), false, pen(_yellow));
    canvas.drawArc(rect, rad(40), rad(110), false, pen(_green));
    canvas.drawArc(rect, rad(0), rad(40), false, pen(_blue));
    // The blue bar into the middle.
    canvas.drawRect(
      Rect.fromLTWH(s / 2, s / 2 - stroke / 2, s / 2, stroke),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(_GooglePainter old) => false;
}
