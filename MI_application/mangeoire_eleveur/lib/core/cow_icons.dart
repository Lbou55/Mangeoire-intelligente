import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Icône tête de vache (liste des vaches, tuiles, etc.).
class CowHeadIcon extends StatelessWidget {
  const CowHeadIcon({super.key, this.size = 24, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _CowHeadPainter(color)),
      );
}

class _CowHeadPainter extends CustomPainter {
  _CowHeadPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.save();
    canvas.scale(s);
    canvas.saveLayer(const Rect.fromLTWH(0, 0, 24, 24), Paint());

    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;

    // Cornes.
    final hornL = Path()
      ..moveTo(8.2, 6.2)
      ..quadraticBezierTo(5.2, 5.6, 4.6, 2.6);
    final hornR = Path()
      ..moveTo(15.8, 6.2)
      ..quadraticBezierTo(18.8, 5.6, 19.4, 2.6);
    canvas.drawPath(hornL, stroke);
    canvas.drawPath(hornR, stroke);

    // Oreilles.
    void ear(double cx, double angle) {
      canvas.save();
      canvas.translate(cx, 8.6);
      canvas.rotate(angle);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 6.2, height: 3.4), fill);
      canvas.restore();
    }

    ear(3.8, -math.pi / 9);
    ear(20.2, math.pi / 9);

    // Tête.
    final head = Path()
      ..moveTo(8.2, 5.6)
      ..lineTo(15.8, 5.6)
      ..cubicTo(17.6, 7.0, 18.0, 10.5, 17.2, 13.2)
      ..cubicTo(16.8, 16.0, 17.6, 18.2, 16.2, 20.2)
      ..cubicTo(15.4, 21.4, 8.6, 21.4, 7.8, 20.2)
      ..cubicTo(6.4, 18.2, 7.2, 16.0, 6.8, 13.2)
      ..cubicTo(6.0, 10.5, 6.4, 7.0, 8.2, 5.6)
      ..close();
    canvas.drawPath(head, fill);

    // Détails découpés (yeux, museau, narines).
    final clear = Paint()..blendMode = BlendMode.clear;
    canvas.drawCircle(const Offset(9.6, 10.6), 1.05, clear);
    canvas.drawCircle(const Offset(14.4, 10.6), 1.05, clear);
    final muzzle = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTRB(8.4, 14.2, 15.6, 19.6), const Radius.circular(3)),
      muzzle,
    );
    canvas.drawCircle(const Offset(10.4, 16.9), 0.75, clear);
    canvas.drawCircle(const Offset(13.6, 16.9), 0.75, clear);

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CowHeadPainter old) => old.color != color;
}

/// Icône patte de vache avec sabot fendu (barre du bas).
class HoofIcon extends StatelessWidget {
  const HoofIcon({super.key, this.size = 24, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _HoofPainter(color)),
      );
}

class _HoofPainter extends CustomPainter {
  _HoofPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.save();
    canvas.scale(s);
    final fill = Paint()..color = color;

    // Jambe.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTRB(9.2, 1.8, 14.8, 12.6), const Radius.circular(2.4)),
      fill,
    );
    // Boulet.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTRB(7.9, 11.6, 16.1, 15.2), const Radius.circular(1.8)),
      fill,
    );
    // Sabot fendu : deux onglons séparés par une fente.
    final left = Path()
      ..moveTo(7.6, 15.9)
      ..lineTo(11.5, 15.9)
      ..lineTo(11.5, 21.6)
      ..lineTo(9.0, 21.6)
      ..quadraticBezierTo(7.2, 21.6, 7.0, 19.8)
      ..close();
    final right = Path()
      ..moveTo(16.4, 15.9)
      ..lineTo(12.5, 15.9)
      ..lineTo(12.5, 21.6)
      ..lineTo(15.0, 21.6)
      ..quadraticBezierTo(16.8, 21.6, 17.0, 19.8)
      ..close();
    canvas.drawPath(left, fill);
    canvas.drawPath(right, fill);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HoofPainter old) => old.color != color;
}
