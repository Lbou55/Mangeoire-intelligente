import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

void _drawText(
  Canvas canvas,
  String text,
  double centerX,
  double top,
  TextStyle style, {
  double maxWidth = 60,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  painter.paint(canvas, Offset(centerX - painter.width / 2, top));
}

String saCompact(double v) {
  if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
  if (v >= 1000) return '${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}k';
  return v.round().toString();
}

/// Barres simples (une série), la dernière barre est mise en avant.
class SaBarChart extends StatelessWidget {
  const SaBarChart({
    super.key,
    required this.labels,
    required this.values,
    required this.color,
    this.height = 170,
  });

  final List<String> labels;
  final List<double> values;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: height,
        child: CustomPaint(
          painter: _BarPainter(
            labels,
            values,
            color,
            context.pal.line,
            context.pal.textGrey,
            context.pal.textDark,
          ),
        ),
      );
}

class _BarPainter extends CustomPainter {
  _BarPainter(
    this.labels,
    this.values,
    this.color,
    this.line,
    this.grey,
    this.dark,
  );

  final List<String> labels;
  final List<double> values;
  final Color color;
  final Color line;
  final Color grey;
  final Color dark;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 20.0;
    const bottom = 22.0;
    final h = size.height - top - bottom;
    final n = values.length;
    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = top + h * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (n == 0) return;
    final maxV = values.fold<double>(0, math.max);
    final scaleMax = maxV <= 0 ? 1.0 : maxV;
    final slot = size.width / n;
    final bw = math.min(slot * 0.58, 34.0);
    final labelStyle = TextStyle(fontSize: 10.5, color: grey);
    final valueStyle =
        TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: dark);
    for (var i = 0; i < n; i++) {
      final x = slot * i + slot / 2;
      var bh = values[i] / scaleMax * h;
      if (values[i] > 0 && bh < 3) bh = 3;
      final isLast = i == n - 1;
      if (bh > 0) {
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x - bw / 2, top + h - bh, bw, bh),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        );
        canvas.drawRRect(
          rect,
          Paint()..color = isLast ? color : color.withAlpha(120),
        );
        _drawText(canvas, saCompact(values[i]), x, top + h - bh - 15,
            valueStyle, maxWidth: slot + 12);
      }
      _drawText(canvas, labels[i], x, size.height - bottom + 6, labelStyle,
          maxWidth: slot + 8);
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => true;
}

/// Barres empilées : [stacks][i] = valeurs de chaque série pour la barre i.
class SaStackedBarChart extends StatelessWidget {
  const SaStackedBarChart({
    super.key,
    required this.labels,
    required this.stacks,
    required this.colors,
    this.height = 180,
  });

  final List<String> labels;
  final List<List<double>> stacks;
  final List<Color> colors;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        height: height,
        child: CustomPaint(
          painter: _StackPainter(
            labels,
            stacks,
            colors,
            context.pal.line,
            context.pal.textGrey,
          ),
        ),
      );
}

class _StackPainter extends CustomPainter {
  _StackPainter(this.labels, this.stacks, this.colors, this.line, this.grey);

  final List<String> labels;
  final List<List<double>> stacks;
  final List<Color> colors;
  final Color line;
  final Color grey;

  @override
  void paint(Canvas canvas, Size size) {
    const top = 8.0;
    const bottom = 22.0;
    final h = size.height - top - bottom;
    final n = stacks.length;
    final grid = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = top + h * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (n == 0) return;
    var maxT = 0.0;
    for (final s in stacks) {
      maxT = math.max(maxT, s.fold<double>(0, (a, b) => a + b));
    }
    final scaleMax = maxT <= 0 ? 1.0 : maxT;
    final slot = size.width / n;
    final bw = math.max(2.0, math.min(slot * 0.66, 22.0));
    final step = (n / 6).ceil().clamp(1, 1000).toInt();
    final labelStyle = TextStyle(fontSize: 10.5, color: grey);
    for (var i = 0; i < n; i++) {
      final x = slot * i + slot / 2;
      var y = top + h;
      final active = <int>[
        for (var k = 0; k < stacks[i].length; k++)
          if (stacks[i][k] > 0) k,
      ];
      for (var j = 0; j < active.length; j++) {
        final k = active[j];
        final segH = stacks[i][k] / scaleMax * h;
        final isTop = j == active.length - 1;
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(x - bw / 2, y - segH, bw, math.max(segH - 1.2, 1)),
          topLeft: Radius.circular(isTop ? 4.0 : 0.0),
          topRight: Radius.circular(isTop ? 4.0 : 0.0),
        );
        canvas.drawRRect(rect, Paint()..color = colors[k % colors.length]);
        y -= segH;
      }
      if (i % step == 0 && i < labels.length) {
        _drawText(canvas, labels[i], x, size.height - bottom + 6, labelStyle,
            maxWidth: slot * step);
      }
    }
  }

  @override
  bool shouldRepaint(_StackPainter old) => true;
}

/// Anneau avec texte au centre.
class SaDonut extends StatelessWidget {
  const SaDonut({
    super.key,
    required this.values,
    required this.colors,
    required this.centerTop,
    required this.centerBottom,
    this.size = 132,
  });

  final List<double> values;
  final List<Color> colors;
  final String centerTop;
  final String centerBottom;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DonutPainter(values, colors, context.pal.line),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerTop,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    color: context.pal.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  centerBottom,
                  style: TextStyle(fontSize: 11.5, color: context.pal.textGrey),
                ),
              ],
            ),
          ),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.values, this.colors, this.track);

  final List<double> values;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(9);
    final total = values.fold<double>(0, (a, b) => a + b);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..color = track;
    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, base);
      return;
    }
    final parts = values.where((v) => v > 0).length;
    final gap = parts > 1 ? 0.07 : 0.0;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = values[i] / total * math.pi * 2;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.01),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16
          ..strokeCap = StrokeCap.round
          ..color = colors[i % colors.length],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => true;
}

class SaLegendDot extends StatelessWidget {
  const SaLegendDot({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: context.pal.textGrey),
          ),
        ],
      );
}
