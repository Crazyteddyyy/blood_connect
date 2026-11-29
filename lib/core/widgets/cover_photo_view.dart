import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Shows a whole photo, centered, inside a box of any shape.
///
/// The photo is scaled to fit, never cropped and never stretched. The empty
/// space around it (when its shape differs from the box) is filled with a
/// soft blurred copy of the same photo, so the box always looks full.
class CoverPhotoView extends StatelessWidget {
  final Uint8List bytes;

  /// Shown if the bytes are not a picture.
  final WidgetBuilder? errorBuilder;

  const CoverPhotoView({super.key, required this.bytes, this.errorBuilder});

  @override
  Widget build(BuildContext context) {
    Widget broken(BuildContext c, Object e, StackTrace? s) =>
        errorBuilder?.call(c) ?? ColoredBox(color: AppColors.border);

    return Stack(
      fit: StackFit.expand,
      children: [
        // The soft backdrop: the same photo, zoomed to fill and blurred.
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Image.memory(bytes,
              fit: BoxFit.cover, errorBuilder: broken, gaplessPlayback: true),
        ),
        ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
        // The photo itself: all of it, in the middle.
        Image.memory(
          bytes,
          fit: BoxFit.contain,
          alignment: Alignment.center,
          errorBuilder: broken,
          gaplessPlayback: true,
        ),
      ],
    );
  }
}
