import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/cow_icons.dart';
import '../core/theme.dart';

/// Loader de marque : tête de vache qui « respire » + ondes qui se propagent.
class AppLoader extends StatefulWidget {
  const AppLoader({super.key, this.compact = false});

  /// Version réduite pour l'intérieur d'une page (sans message).
  final bool compact;

  @override
  State<AppLoader> createState() => _AppLoaderState();
}

class _AppLoaderState extends State<AppLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final size = widget.compact ? 84.0 : 150.0;
    final core = widget.compact ? 46.0 : 74.0;
    final loader = SizedBox(
      width: size,
      height: size,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final pulse = 1 + 0.07 * math.sin(_c.value * 2 * math.pi);
            return CustomPaint(
              painter: _RipplePainter(_c.value, p.primary),
              child: Center(
                child: Transform.scale(
                  scale: pulse,
                  child: Container(
                    width: core,
                    height: core,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          p.primarySoft,
                          p.highlight.withAlpha(90),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: p.primary.withAlpha(50),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Center(
                      child: CowHeadIcon(size: core * 0.56, color: p.primary),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    return Center(child: loader);
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxR = size.width / 2;
    for (var i = 0; i < 2; i++) {
      final v = (t + i * 0.5) % 1.0;
      final eased = Curves.easeOutCubic.transform(v);
      final radius = maxR * (0.45 + 0.55 * eased);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withAlpha(((1 - v) * 90).round()),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t || old.color != color;
}

/// Fait balayer une lueur sur tous les [SkeletonBox] descendants.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF1A2A20) : const Color(0xFFE2EBE3);
    final glow = dark ? const Color(0xFF2A4132) : const Color(0xFFF7FBF7);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            colors: [base, glow, base],
            stops: const [0.25, 0.5, 0.75],
            transform: _SlideTransform(-1 + 2 * _c.value),
          ).createShader(rect),
          child: child,
        ),
      ),
    );
  }
}

class _SlideTransform extends GradientTransform {
  const _SlideTransform(this.percent);
  final double percent;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * percent, 0, 0);
}

/// Bloc gris (à placer dans un [Shimmer]).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(radius),
        ),
      );
}

/// Carte « fantôme » : avatar + deux lignes de texte.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.height = 78});
  final double height;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: context.pal.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: context.pal.line),
        ),
        child: const Row(
          children: [
            SkeletonBox(width: 46, height: 46, radius: 16),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 130, height: 14),
                  SizedBox(height: 10),
                  SkeletonBox(width: 80, height: 11),
                ],
              ),
            ),
            SkeletonBox(width: 44, height: 22, radius: 11),
          ],
        ),
      );
}

/// Liste de cartes fantômes (vaches, éleveurs, alertes, mangeoires).
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 6, this.itemHeight = 78});
  final int count;
  final double itemHeight;

  @override
  Widget build(BuildContext context) => Shimmer(
        child: Column(
          children: [
            for (var i = 0; i < count; i++) ...[
              SkeletonCard(height: itemHeight),
              const SizedBox(height: 12),
            ],
          ],
        ),
      );
}

/// Squelette de l'accueil : grande tuile + 2 petites + liste.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tile(double h) => Container(
          height: h,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.pal.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: context.pal.line),
          ),
          child: const Row(
            children: [
              SkeletonBox(width: 44, height: 44, radius: 14),
              SizedBox(width: 14),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 54, height: 20),
                  SizedBox(height: 8),
                  SkeletonBox(width: 90, height: 11),
                ],
              ),
            ],
          ),
        );
    return Shimmer(
      child: Column(
        children: [
          const SizedBox(height: 4),
          tile(110),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: tile(76)),
              const SizedBox(width: 12),
              Expanded(child: tile(76)),
            ],
          ),
          const SizedBox(height: 26),
          const Align(
            alignment: Alignment.centerLeft,
            child: SkeletonBox(width: 140, height: 18),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < 3; i++) ...[
            const SkeletonCard(),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// Fondu entre deux états (chargement → contenu). Donner une `key` à chaque
/// état pour que la transition se déclenche.
class FadeSwitch extends StatelessWidget {
  const FadeSwitch({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 150),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, if (current != null) current],
        ),
        child: child,
      );
}
