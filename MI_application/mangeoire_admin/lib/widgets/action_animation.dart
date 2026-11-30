import '../core/sa_strings.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Actions qui ont une animation.
final kAnimatedActions = ['sell', 'vet', 'butcher', 'weigh'];

Map<String, String> get _titles => {
      'sell': tr('Sell the cow'),
      'vet': tr('Call the vet'),
      'butcher': tr('Send to the butcher'),
      'weigh': tr('Weigh the cow'),
    };

List<String> _assetsFor(String action) => switch (action) {
      'sell' => ['cow', 'dollar'],
      'butcher' => ['cow', 'knife'],
      'weigh' => ['cow', 'cowfill', 'scale'],
      'vet' => ['cow', 'vet'],
      _ => [],
    };

/// Joue l'animation de l'action en plein écran (environ 3 secondes), puis se
/// ferme toute seule. Un appui n'importe où la ferme plus tôt.
Future<void> showActionAnimation(BuildContext context, String action) async {
  if (!kAnimatedActions.contains(action)) return;
  try {
    await Future.wait([
      for (final name in _assetsFor(action))
        precacheImage(AssetImage('assets/anim/$name.png'), context),
    ]);
  } catch (_) {
    return; // image manquante : on n'affiche simplement pas l'animation
  }
  if (!context.mounted) return;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black54,
    transitionDuration: Duration(milliseconds: 180),
    pageBuilder: (dialogContext, animation, secondary) =>
        _ActionAnimationDialog(action: action),
    transitionBuilder: (dialogContext, animation, secondary, child) =>
        FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: 0.94, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOut),
        ),
        child: child,
      ),
    ),
  );
}

class _ActionAnimationDialog extends StatefulWidget {
  _ActionAnimationDialog({required this.action});

  final String action;

  @override
  State<_ActionAnimationDialog> createState() => _ActionAnimationDialogState();
}

class _ActionAnimationDialogState extends State<_ActionAnimationDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 3300),
  );
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _controller.forward().whenComplete(() async {
      await Future<void>.delayed(Duration(milliseconds: 350));
      _close();
    });
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _close,
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 420),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => ActionScene(
                        action: widget.action,
                        t: _controller.value,
                        accent: Color(0xFF2E9E5B),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: ListenableBuilder(
                        listenable: SaLang.instance,
                        builder: (context, _) => Text(
                          _titles[widget.action] ?? '',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF16231B),
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

double _seg(double t, double a, double b, [Curve curve = Curves.linear]) {
  if (t <= a) return 0;
  if (t >= b) return 1;
  return curve.transform((t - a) / (b - a));
}

double _lerp(double a, double b, double p) => a + (b - a) * p;

double _bump(double t, double center, double width) {
  final d = (t - center).abs();
  return d >= width ? 0 : 0.5 + 0.5 * math.cos(math.pi * d / width);
}

/// Une scène à l'instant [t] (0 à 1). Les tailles sont en « u » = 1 % de la
/// largeur, sur un cadre 4:3.
class ActionScene extends StatelessWidget {
  ActionScene({
    super.key,
    required this.action,
    required this.t,
    required this.accent,
  });

  final String action;
  final double t;
  final Color accent;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final u = w / 100;
          final children = switch (action) {
            'sell' => _sell(u),
            'butcher' => _butcher(u),
            'weigh' => _weigh(u),
            'vet' => _vet(u),
            _ => <Widget>[],
          };
          return SizedBox(
            width: w,
            height: u * 75,
            child: ClipRect(child: Stack(children: children)),
          );
        },
      );

  Widget _img(String name) =>
      Image.asset('assets/anim/$name.png', fit: BoxFit.fill);

  Widget _box(double u, double x, double y, double w, double h, Widget child) =>
      Positioned(
        left: x * u,
        top: y * u,
        width: w * u,
        height: h * u,
        child: child,
      );

  Widget _ring(double u, double cx, double cy, double size, double start) {
    final p = _seg(t, start, start + 0.16, Curves.easeOut);
    if (p <= 0 || p >= 1) return SizedBox.shrink();
    return _box(
      u,
      cx - size / 2,
      cy - size / 2,
      size,
      size,
      Opacity(
        opacity: 0.9 * (1 - p),
        child: Transform.scale(
          scale: 1 + 1.1 * p,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accent, width: 0.7 * u),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ Vendre
  List<Widget> _sell(double u) {
    final cowX = t < 0.55
        ? _lerp(70, 0, _seg(t, 0, 0.2, Curves.easeOut))
        : _lerp(0, -70, _seg(t, 0.55, 0.75, Curves.easeInOut));
    var coinY = _lerp(-60, 0, _seg(t, 0.1, 0.38, Curves.easeIn));
    coinY -= 6 * math.sin(_seg(t, 0.38, 0.48) * math.pi);
    final spin = _seg(t, 0.48, 0.70, Curves.easeInOut) * 4 * math.pi;
    final move = _seg(t, 0.72, 0.9, Curves.easeOut);
    final coinX = _lerp(0, -26.5, move);
    final coinScale =
        _lerp(1, 1.3, move) + 0.08 * math.sin(_seg(t, 0.48, 0.70) * math.pi);
    final rotation = Matrix4.identity()
      ..setEntry(3, 2, 0.0012)
      ..rotateY(spin);
    final coinMatrix = Matrix4.translationValues(coinX * u, coinY * u, 0) *
        Matrix4.diagonal3Values(coinScale, coinScale, 1) *
        rotation;
    return [
      _box(u, 14, 66, 72, 0.5, ColoredBox(color: Color(0x1F000000))),
      _box(
        u,
        8,
        25,
        46,
        34.8,
        Transform.translate(offset: Offset(cowX * u, 0), child: _img('cow')),
      ),
      _ring(u, 76, 37.4, 26, 0.66),
      _ring(u, 76, 37.4, 26, 0.72),
      _box(
        u,
        63,
        24.5,
        26,
        25.8,
        Transform(
          alignment: Alignment.center,
          transform: coinMatrix,
          child: _img('dollar'),
        ),
      ),
    ];
  }

  // ---------------------------------------------------------------- Boucherie
  List<Widget> _butcher(double u) {
    final sep = _seg(t, 0.46, 0.64, Curves.easeOutBack);
    Widget half(bool upper) {
      final sign = upper ? -1.0 : 1.0;
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.translationValues(
              sign * 6.5 * u * sep,
              sign * 6.5 * u * sep,
              0,
            ) *
            Matrix4.rotationZ(sign * 0.105 * sep),
        child: ClipPath(clipper: _DiagClipper(upper), child: _img('cow')),
      );
    }

    final double off;
    if (t < 0.12) {
      off = _lerp(42, 38, _seg(t, 0, 0.12));
    } else if (t < 0.46) {
      off = _lerp(38, -30, _seg(t, 0.12, 0.46, Curves.easeIn));
    } else {
      off = _lerp(-30, -48, _seg(t, 0.46, 0.64, Curves.easeOut));
    }
    final knifeRot = t < 0.12
        ? _lerp(0.07, 0.24, _seg(t, 0, 0.1))
        : _lerp(0.24, 0.07, _seg(t, 0.12, 0.2));
    final knifeOpacity = _seg(t, 0, 0.08) * (1 - _seg(t, 0.55, 0.66));
    final grow = _seg(t, 0.14, 0.46);
    final crackOpacity = 1 - _seg(t, 0.62, 0.8);
    return [
      _box(
          u,
          20,
          15,
          60,
          45.4,
          Stack(children: [
            Positioned.fill(child: half(true)),
            Positioned.fill(child: half(false)),
          ])),
      if (grow > 0 && crackOpacity > 0)
        _box(
          u,
          8.5,
          14.7,
          64.2,
          0.55,
          Opacity(
            opacity: crackOpacity,
            child: Transform(
              alignment: Alignment.centerRight,
              transform: Matrix4.rotationZ(-math.pi / 4) *
                  Matrix4.diagonal3Values(grow, 1, 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(u),
                ),
              ),
            ),
          ),
        ),
      _box(
        u,
        32,
        21,
        36,
        33.3,
        Opacity(
          opacity: knifeOpacity.clamp(0.0, 1.0).toDouble(),
          child: Transform.translate(
            offset: Offset(off * u, -off * u),
            child: Transform.rotate(angle: knifeRot, child: _img('knife')),
          ),
        ),
      ),
    ];
  }

  // ------------------------------------------------------------------- Pesée
  List<Widget> _weigh(double u) {
    var cowY = _lerp(-36, 0, _seg(t, 0, 0.28, Curves.easeIn));
    cowY += 1.8 * math.sin(math.pi * _seg(t, 0.28, 0.36));
    cowY -= 1.0 * math.sin(math.pi * _seg(t, 0.36, 0.44));
    final squash = math.sin(math.pi * _seg(t, 0.28, 0.44));
    final double v;
    if (t < 0.45) {
      v = 0;
    } else if (t < 0.65) {
      v = _lerp(0, 546, _seg(t, 0.45, 0.65, Curves.easeOut));
    } else if (t < 0.72) {
      v = _lerp(546, 462, _seg(t, 0.65, 0.72));
    } else if (t < 0.78) {
      v = _lerp(462, 488, _seg(t, 0.72, 0.78));
    } else {
      v = _lerp(488, 480, _seg(t, 0.78, 0.84));
    }
    final settled = t >= 0.84;
    return [
      _box(
        u,
        22,
        33,
        56,
        37.8,
        Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(
            1 + 0.025 * squash,
            1 - 0.06 * squash,
            1,
          ),
          child: _img('scale'),
        ),
      ),
      _box(
        u,
        36,
        24.2,
        28,
        21.3,
        Opacity(
          opacity: _seg(t, 0, 0.03),
          child: Transform.translate(
            offset: Offset(0, cowY * u),
            child: Stack(
              children: [
                Positioned.fill(child: _img('cowfill')),
                Positioned.fill(child: _img('cow')),
              ],
            ),
          ),
        ),
      ),
      _box(
        u,
        41,
        58,
        20,
        6.8,
        Center(
          child: Text(
            '${v.round()} ${tr('kg')}',
            style: TextStyle(
              fontSize: 3.6 * u,
              fontWeight: FontWeight.w700,
              color: settled ? accent : Color(0xFF0B0B0C),
              decoration: TextDecoration.none,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    ];
  }

  // ------------------------------------------------------------- Vétérinaire
  List<Widget> _vet(double u) {
    final enter = _seg(t, 0, 0.28, Curves.easeOutCubic);
    final press = 0.9 * math.sin(math.pi * _seg(t, 0.28, 0.34));
    final pulse = 1 +
        0.035 *
            (_bump(t, 0.36, 0.025) +
                _bump(t, 0.52, 0.025) +
                _bump(t, 0.68, 0.025)) +
        0.02 *
            (_bump(t, 0.40, 0.025) +
                _bump(t, 0.56, 0.025) +
                _bump(t, 0.72, 0.025));
    return [
      _box(
        u,
        10,
        8,
        56,
        42.4,
        Opacity(
          opacity: 0.35,
          child: Transform.scale(
            scale: pulse,
            alignment: Alignment(0.24, 0.1),
            child: _img('cow'),
          ),
        ),
      ),
      _box(
        u,
        8,
        55,
        84,
        14,
        CustomPaint(
          painter: _EcgPainter(_seg(t, 0.30, 0.92), accent),
        ),
      ),
      for (final c in [0.36, 0.52, 0.68]) _beatRing(u, c),
      _box(
        u,
        24,
        15.6,
        24,
        25.6,
        Opacity(
          opacity: _seg(t, 0, 0.04),
          child: Transform.translate(
            offset:
                Offset(30 * (1 - enter) * u, (-30 * (1 - enter) + press) * u),
            child: Transform.rotate(
              angle: 0.436 * (1 - enter),
              child: _img('vet'),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _beatRing(double u, double start) {
    final p = _seg(t, start, start + 0.09, Curves.easeOut);
    if (p <= 0 || p >= 1) return SizedBox.shrink();
    return _box(
      u,
      37.5,
      26.2,
      10,
      10,
      Opacity(
        opacity: 0.85 * (1 - p),
        child: Transform.scale(
          scale: 0.3 + 1.7 * p,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accent, width: 0.6 * u),
            ),
          ),
        ),
      ),
    );
  }
}

/// Coupe en diagonale à 45° passant par le centre : du haut à droite vers le
/// bas à gauche.
class _DiagClipper extends CustomClipper<Path> {
  _DiagClipper(this.upper);

  final bool upper;

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final top = w / 2 + h / 2;
    final bottom = w / 2 - h / 2;
    final path = Path();
    if (upper) {
      path
        ..moveTo(0, 0)
        ..lineTo(top, 0)
        ..lineTo(bottom, h)
        ..lineTo(0, h);
    } else {
      path
        ..moveTo(top, 0)
        ..lineTo(w, 0)
        ..lineTo(w, h)
        ..lineTo(bottom, h);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_DiagClipper oldClipper) => oldClipper.upper != upper;
}

class _EcgPainter extends CustomPainter {
  _EcgPainter(this.progress, this.color);

  final double progress;
  final Color color;

  Path _path() {
    final p = Path()
      ..moveTo(0, 7)
      ..lineTo(2, 7);
    var x = 2.0;
    void beat() {
      x += 4;
      p.lineTo(x, 7);
      x += 2;
      p.lineTo(x, 5.5);
      x += 2;
      p.lineTo(x, 7);
      x += 2;
      p.lineTo(x, 7);
      x += 1.5;
      p.lineTo(x, 1);
      x += 2;
      p.lineTo(x, 12);
      x += 1.5;
      p.lineTo(x, 7);
      x += 3;
      p.lineTo(x, 7);
      x += 3;
      p.lineTo(x, 4.5);
      x += 3;
      p.lineTo(x, 7);
    }

    beat();
    x += 4;
    p.lineTo(x, 7);
    beat();
    x += 4;
    p.lineTo(x, 7);
    beat();
    p.lineTo(84, 7);
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 84;
    final sy = size.height / 14;
    final base = Paint()
      ..color = Color(0x1F000000)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, 7 * sy),
      Offset(size.width, 7 * sy),
      base,
    );
    if (progress <= 0) return;
    final scaled = _path().transform(
      Matrix4.diagonal3Values(sx, sy, 1).storage,
    );
    final metric = scaled.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * progress.clamp(0, 1));
    canvas.drawPath(
      drawn,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.011
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_EcgPainter old) =>
      old.progress != progress || old.color != color;
}
