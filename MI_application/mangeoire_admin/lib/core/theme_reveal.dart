import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'theme.dart';

/// Enveloppe l'app pour animer le changement clair/sombre :
///  - vers le sombre : la nuit se propage depuis le bouton sur tout l'écran ;
///  - vers le clair : le bouton « aspire » le sombre (le cercle sombre se
///    rétrécit vers le bouton) et le clair revient.
class ThemeReveal extends StatefulWidget {
  ThemeReveal({super.key, required this.child});

  final Widget child;

  static final GlobalKey<ThemeRevealState> revealKey =
      GlobalKey<ThemeRevealState>();

  @override
  State<ThemeReveal> createState() => ThemeRevealState();

  /// Bascule le thème avec l'animation, à partir du centre de [originContext].
  static Future<void> toggle(BuildContext originContext) async {
    final toDark = !ThemeController.instance.isDark;
    var origin = Offset.zero;
    final box = originContext.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      origin = box.localToGlobal(box.size.center(Offset.zero));
    }
    final state = revealKey.currentState;
    if (state == null) {
      await ThemeController.instance.setDark(toDark);
      return;
    }
    await state.run(origin, toDark);
  }
}

class ThemeRevealState extends State<ThemeReveal>
    with SingleTickerProviderStateMixin {
  final _boundaryKey = GlobalKey();
  late final AnimationController _controller;

  ui.Image? _snapshot;
  Offset _origin = Offset.zero;
  bool _toDark = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 780),
    );
  }

  @override
  void dispose() {
    _snapshot?.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> run(Offset origin, bool toDark) async {
    if (_busy) return;
    _busy = true;
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary) {
        await ThemeController.instance.setDark(toDark);
        return;
      }
      // Capture un peu moins nette (max 2x) : beaucoup plus léger à dessiner
      // à chaque frame, sans différence visible pendant le mouvement.
      final ratio = math.min(MediaQuery.of(context).devicePixelRatio, 2.0);
      final image = await boundary.toImage(pixelRatio: ratio);
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() {
        _snapshot?.dispose();
        _snapshot = image;
        _origin = origin;
        _toDark = toDark;
      });
      _controller.value = 0;
      // 1) On attend que la capture soit bien affichée par-dessus l'écran.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      // 2) Le nouveau thème est appliqué SOUS la capture : la reconstruction
      //    de tous les écrans (lourde) se fait avant que l'animation démarre,
      //    donc plus de saccade au début.
      ThemeController.instance.setDark(toDark);
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      // 3) Ensuite seulement, on révèle.
      await _controller.forward();
      if (!mounted) return;
      setState(() {
        _snapshot?.dispose();
        _snapshot = null;
      });
    } catch (_) {
      await ThemeController.instance.setDark(toDark);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: _boundaryKey, child: widget.child),
        if (snapshot != null)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  painter: _RevealPainter(
                    image: snapshot,
                    origin: _origin,
                    t: Curves.easeInOutCubic.transform(_controller.value),
                    toDark: _toDark,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RevealPainter extends CustomPainter {
  _RevealPainter({
    required this.image,
    required this.origin,
    required this.t,
    required this.toDark,
  });

  final ui.Image image;
  final Offset origin;
  final double t;
  final bool toDark;

  @override
  void paint(Canvas canvas, Size size) {
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    final maxR = corners.map((c) => (c - origin).distance).reduce(math.max);
    // Vers le sombre : trou qui grandit dans l'ancien écran clair.
    // Vers le clair : l'ancien écran sombre rétrécit vers le bouton.
    final radius = toDark ? maxR * t : maxR * (1 - t);

    final path = Path();
    if (toDark) {
      path
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(Rect.fromCircle(center: origin, radius: radius));
    } else {
      path.addOval(Rect.fromCircle(center: origin, radius: radius));
    }

    canvas.save();
    canvas.clipPath(path);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()
        ..filterQuality = FilterQuality.low
        ..isAntiAlias = false,
    );
    canvas.restore();

    if (radius > 2 && radius < maxR - 2) {
      // Anneau lumineux sans flou (le flou coûtait cher à chaque frame) :
      // un trait large très transparent + un trait fin.
      final glow = toDark ? Color(0xFF7ACB8A) : Color(0xFFFFFFFF);
      final fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      canvas.drawCircle(
        origin,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..color = glow.withAlpha((34 * fade).round()),
      );
      canvas.drawCircle(
        origin,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = glow.withAlpha((140 * fade).round()),
      );
    }
  }

  @override
  bool shouldRepaint(_RevealPainter old) =>
      old.t != t || old.image != image || old.origin != origin;
}
