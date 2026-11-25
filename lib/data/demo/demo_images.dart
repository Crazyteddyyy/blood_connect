import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'demo_activity.dart';

/// The pictures for the demo: a profile photo for each donor and a cover for
/// each campaign. Both come back as `data:image/...;base64,...` text, because
/// the free plan has no file storage (photos live inside the documents).
abstract class DemoImages {
  /// The profile photo of the donor at [index], or null for none.
  Future<String?> avatar(int index);

  /// The cover picture of the campaign at [index] in [demoCampaigns], as
  /// plain base64 text (the way campaigns keep their photo).
  Future<String?> cover(int index);
}

/// No pictures. Used where none are wanted.
class NoDemoImages implements DemoImages {
  const NoDemoImages();

  @override
  Future<String?> avatar(int index) async => null;

  @override
  Future<String?> cover(int index) async => null;
}

/// Photos that ship with the app (`assets/demo/avatars/01.jpg` and so on),
/// and covers drawn on the spot.
class BundledDemoImages implements DemoImages {
  const BundledDemoImages();

  @override
  Future<String?> avatar(int index) async {
    final name = '${index + 1}'.padLeft(2, '0');
    try {
      final data = await rootBundle.load('assets/demo/avatars/$name.jpg');
      return 'data:image/jpeg;base64,${base64Encode(data.buffer.asUint8List())}';
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> cover(int index) {
    final c = demoCampaigns[index];
    return drawCover(
      title: c.title,
      subtitle: c.subtitle,
      colorA: Color(c.colorA),
      colorB: Color(c.colorB),
    );
  }
}

/// Draws a campaign cover (800 x 400): a colour sweep, soft circles, a blood
/// drop, the title and a line under it. Returns the PNG as base64 text.
Future<String?> drawCover({
  required String title,
  required String subtitle,
  required Color colorA,
  required Color colorB,
}) async {
  const w = 800.0, h = 400.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, w, h));

  canvas.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(w, h), [
        colorA,
        colorB,
      ]),
  );

  final soft = Paint()..color = Colors.white.withValues(alpha: 0.08);
  canvas.drawCircle(const Offset(740, 40), 170, soft);
  canvas.drawCircle(const Offset(640, 360), 120, soft);
  canvas.drawCircle(const Offset(60, 380), 90, soft);

  // A blood drop, left of the words.
  const cx = 150.0, cy = 200.0, r = 70.0;
  final drop = Path()
    ..moveTo(cx, cy - 1.45 * r)
    ..cubicTo(
      cx + 0.35 * r,
      cy - 0.7 * r,
      cx + r,
      cy - 0.1 * r,
      cx + r,
      cy + 0.45 * r,
    )
    ..cubicTo(
      cx + r,
      cy + 1.05 * r,
      cx + 0.5 * r,
      cy + 1.4 * r,
      cx,
      cy + 1.4 * r,
    )
    ..cubicTo(
      cx - 0.5 * r,
      cy + 1.4 * r,
      cx - r,
      cy + 1.05 * r,
      cx - r,
      cy + 0.45 * r,
    )
    ..cubicTo(
      cx - r,
      cy - 0.1 * r,
      cx - 0.35 * r,
      cy - 0.7 * r,
      cx,
      cy - 1.45 * r,
    )
    ..close();
  canvas.drawPath(drop, Paint()..color = Colors.white);
  canvas.drawPath(
    Path()..addArc(
      Rect.fromCircle(center: const Offset(cx - 22, cy + 38), radius: 26),
      math.pi * 0.55,
      math.pi * 0.5,
    ),
    Paint()
      ..color = colorA.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round,
  );

  void text(
    String s,
    double size,
    FontWeight weight,
    double top,
    double alpha,
  ) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: size,
          fontWeight: weight,
          height: 1.15,
          color: Colors.white.withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 3,
      ellipsis: '...',
    )..layout(maxWidth: 520);
    p.paint(canvas, Offset(250, top));
  }

  text(title, 46, FontWeight.w800, 120, 1);
  text(subtitle, 24, FontWeight.w500, 290, 0.85);

  final picture = recorder.endRecording();
  final image = await picture.toImage(w.toInt(), h.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) return null;
  // Plain base64 text, which is how campaign covers are kept (not a data
  // address like profile photos).
  return base64Encode(bytes.buffer.asUint8List());
}
