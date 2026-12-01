import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'common.dart';

/// Home header of the admin app, in blue: gradient, wave bottom edge,
/// floating translucent bubbles, soft slide-in. Put your content in [child]
/// (it is already inside a SafeArea and has padding).
class WaveHeader extends StatelessWidget {
  const WaveHeader({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * -36), child: child),
      ),
      child: ClipPath(
        clipper: const _WaveClipper(),
        child: Container(
          decoration: BoxDecoration(gradient: p.header),
          child: Stack(
            children: [
              const Positioned.fill(child: _AnimatedBubbles()),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 14, 44),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round translucent icon button for the header (same as the admin app).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip = '',
    this.badge = 0,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final int badge;

  @override
  Widget build(BuildContext context) {
    Widget ic = Icon(icon, color: Colors.white, size: 21);
    if (badge > 0) {
      ic = Badge(
        backgroundColor: kNotifRed,
        label: Text(badge > 99 ? '99+' : formatNumber(context, badge)),
        child: ic,
      );
    }
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withAlpha(30),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(width: 40, height: 40, child: Center(child: ic)),
        ),
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  const _WaveClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(0, h - 26)
      ..quadraticBezierTo(w * 0.22, h + 4, w * 0.5, h - 20)
      ..quadraticBezierTo(w * 0.78, h - 44, w, h - 14)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(_WaveClipper oldClipper) => false;
}

class _AnimatedBubbles extends StatefulWidget {
  const _AnimatedBubbles();

  @override
  State<_AnimatedBubbles> createState() => _AnimatedBubblesState();
}

class _AnimatedBubblesState extends State<_AnimatedBubbles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(painter: _BubblesPainter(_c.value)),
        ),
      );
}

class _BubblesPainter extends CustomPainter {
  _BubblesPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final a = t * math.pi * 2;
    void bubble(double fx, double fy, double r, double phase, int alpha) {
      final dx = math.sin(a + phase) * 14;
      final dy = math.cos(a + phase) * 10;
      canvas.drawCircle(
        Offset(size.width * fx + dx, size.height * fy + dy),
        r,
        Paint()..color = Colors.white.withAlpha(alpha),
      );
    }

    bubble(0.86, 0.12, 70, 0, 16);
    bubble(0.12, 0.78, 54, 2, 12);
    bubble(0.58, 0.28, 26, 4, 14);
    bubble(0.32, 0.18, 16, 1, 18);
    bubble(0.94, 0.62, 22, 3, 14);
  }

  @override
  bool shouldRepaint(_BubblesPainter old) => old.t != t;
}
