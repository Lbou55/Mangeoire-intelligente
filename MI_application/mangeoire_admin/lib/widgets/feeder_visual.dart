import 'package:flutter/material.dart';

import '../core/cow_icons.dart';
import '../core/theme.dart';
import 'widgets.dart';

/// Dessin 2D d'une mangeoire (statique, sans animation) : fenêtre de niveau
/// d'aliment restant, voyant en ligne / hors ligne, quantité sur la façade et,
/// si une vache est présente, son identifiant dans un cadre.
class FeederVisual extends StatelessWidget {
  const FeederVisual({
    super.key,
    required this.ratio,
    required this.online,
    required this.quantityKg,
    required this.capacityKg,
    this.cowId,
  });

  /// Niveau de remplissage entre 0 et 1.
  final double ratio;
  final bool online;
  final double quantityKg;
  final double capacityKg;

  /// Vache actuellement à la mangeoire (null = aucune info / personne).
  final String? cowId;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final level = ratio.clamp(0.0, 1.0);
    final low = level < 0.15;
    final percent = (level * 100).round();
    return AspectRatio(
      aspectRatio: 1.75,
      child: LayoutBuilder(
        builder: (context, c) {
          final h = c.maxHeight;
          return ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card - 4),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [p.primarySoft, p.surface],
                    ),
                  ),
                ),
                CustomPaint(
                  painter: _TroughPainter(
                    level: level,
                    body: p.secondary,
                    floor: p.line,
                    online: online,
                  ),
                ),
                // Plaque d'information sur la façade.
                Positioned(
                  left: 0,
                  right: 0,
                  top: h * 0.625,
                  height: h * 0.1,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${quantityKg.toStringAsFixed(1)} kg',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            TextSpan(
                              text:
                                  '  /  ${capacityKg.toStringAsFixed(1)} kg  ·  $percent%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Row(
                    children: [
                      _StatusChip(online: online),
                      if (low) ...[
                        const SizedBox(width: 6),
                        Pill('Low feed', p.warn,
                            icon: Icons.warning_amber_rounded),
                      ],
                    ],
                  ),
                ),
                if (cowId != null)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _CowFrame(cowId: cowId!),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = online ? const Color(0xFF2E9E5B) : kNotifRed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: p.surface.withAlpha(220),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(90)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            online ? 'Online' : 'Offline',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: p.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _CowFrame extends StatelessWidget {
  const _CowFrame({required this.cowId});
  final String cowId;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      constraints: const BoxConstraints(minWidth: 62, maxWidth: 96),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.accent, width: 1.6),
        boxShadow: [
          BoxShadow(color: p.accent.withAlpha(60), blurRadius: 10),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CowHeadIcon(size: 26, color: p.primary),
          const SizedBox(height: 3),
          Text(
            cowId,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: p.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _TroughPainter extends CustomPainter {
  _TroughPainter({
    required this.level,
    required this.body,
    required this.floor,
    required this.online,
  });

  final double level;
  final Color body;
  final Color floor;
  final bool online;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bodyDark = Color.lerp(body, Colors.black, 0.35)!;
    final bodyLight = Color.lerp(body, Colors.white, 0.2)!;
    final floorTop = h * 0.86;

    // Sol + ombre.
    canvas.drawRect(Rect.fromLTRB(0, floorTop, w, h), Paint()..color = floor);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.5, floorTop + 3), width: w * 0.72, height: h * 0.07),
      Paint()
        ..color = Colors.black.withAlpha(46)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Pieds.
    final leg = Paint()..color = bodyDark;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(w * 0.2, h * 0.7, w * 0.26, floorTop + 2),
          const Radius.circular(3)),
      leg,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(w * 0.74, h * 0.7, w * 0.8, floorTop + 2),
          const Radius.circular(3)),
      leg,
    );

    // Corps de la mangeoire.
    final top = h * 0.3;
    final bottom = h * 0.74;
    final bodyPath = Path()
      ..moveTo(w * 0.08, top)
      ..lineTo(w * 0.92, top)
      ..lineTo(w * 0.83, bottom)
      ..lineTo(w * 0.17, bottom)
      ..close();
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bodyLight, bodyDark],
        ).createShader(Rect.fromLTRB(0, top, w, bottom)),
    );

    // Bord supérieur.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(w * 0.05, top - h * 0.035, w * 0.95, top + h * 0.03),
        Radius.circular(h * 0.03),
      ),
      Paint()..color = bodyLight,
    );

    // Fenêtre de niveau.
    final win = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.22, h * 0.37, w * 0.78, h * 0.6),
      Radius.circular(h * 0.04),
    );
    canvas.save();
    canvas.clipRRect(win);
    canvas.drawRect(win.outerRect, Paint()..color = const Color(0xFF16221A));
    final r = win.outerRect;
    final fillTop = r.bottom - r.height * level;
    if (level > 0.005) {
      final path = Path()
        ..moveTo(r.left, r.bottom)
        ..lineTo(r.left, fillTop);
      path.lineTo(r.right, fillTop);
      path
        ..lineTo(r.right, r.bottom)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8B84E), Color(0xFFC98E2B)],
          ).createShader(Rect.fromLTRB(r.left, fillTop, r.right, r.bottom)),
      );
      // Grains.
      final grain = Paint()..color = const Color(0xFF9C6B16).withAlpha(150);
      for (var i = 0; i < 46; i++) {
        final gx = r.left + ((i * 37) % 100) / 100 * r.width;
        final gy = fillTop + 5 + ((i * 53) % 100) / 100 * (r.bottom - fillTop);
        if (gy < r.bottom - 1) canvas.drawCircle(Offset(gx, gy), 1.5, grain);
      }
    }
    // Graduations 25 / 50 / 75 %.
    final tick = Paint()
      ..color = Colors.white.withAlpha(120)
      ..strokeWidth = 1.4;
    for (final q in const [0.25, 0.5, 0.75]) {
      final y = r.bottom - r.height * q;
      canvas.drawLine(Offset(r.right - 11, y), Offset(r.right - 3, y), tick);
    }
    canvas.restore();
    canvas.drawRRect(
      win,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withAlpha(110),
    );

    // Voyant sur le bord.
    final led = online ? const Color(0xFF3DDC84) : kNotifRed;
    final ledCenter = Offset(w * 0.5, top - h * 0.002);
    canvas.drawCircle(
      ledCenter,
      h * 0.03,
      Paint()
        ..color = led.withAlpha(120)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(ledCenter, h * 0.016, Paint()..color = led);
  }

  @override
  bool shouldRepaint(_TroughPainter old) =>
      old.level != level ||
      old.body != body ||
      old.floor != floor ||
      old.online != online;
}
