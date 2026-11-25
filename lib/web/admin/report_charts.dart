import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// One bar or slice: a label, a number and a colour.
class ChartItem {
  final String label;
  final int value;
  final Color color;
  const ChartItem(this.label, this.value, this.color);
}

/// A card with a title and a chart inside.
class ChartCard extends StatelessWidget {
  final String title;
  final Widget child;
  final double width;
  const ChartCard({
    super.key,
    required this.title,
    required this.child,
    this.width = 420,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Vertical bars, one per item. The number sits on top of each bar.
class BarChart extends StatelessWidget {
  final List<ChartItem> items;
  final double height;
  const BarChart({super.key, required this.items, this.height = 140});

  @override
  Widget build(BuildContext context) {
    final top = items.fold<int>(0, (m, i) => math.max(m, i.value));
    return SizedBox(
      height: height + 40,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final i in items)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${i.value}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      height: top == 0
                          ? 2
                          : math.max(2, height * i.value / top),
                      decoration: BoxDecoration(
                        color: i.color,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      i.label,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A ring split into slices, with a legend beside it.
class DonutChart extends StatelessWidget {
  final List<ChartItem> items;
  const DonutChart({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    final total = items.fold<int>(0, (s, i) => s + i.value);
    return Row(
      children: [
        SizedBox(
          width: 120,
          height: 120,
          child: CustomPaint(
            painter: _DonutPainter(items, total),
            child: Center(
              child: Text(
                '$total',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final i in items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: i.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(i.label)),
                      Text(
                        '${i.value}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<ChartItem> items;
  final int total;
  _DonutPainter(this.items, this.total);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    if (total == 0) {
      canvas.drawArc(
        arc,
        0,
        math.pi * 2,
        false,
        paint..color = AppColors.divider,
      );
      return;
    }
    var start = -math.pi / 2;
    for (final i in items) {
      if (i.value == 0) continue;
      final sweep = math.pi * 2 * i.value / total;
      canvas.drawArc(arc, start, sweep, false, paint..color = i.color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.total != total || old.items != items;
}
