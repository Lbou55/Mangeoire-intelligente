import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../core/cow_icons.dart';
import '../core/theme.dart';
import '../core/strings.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;

  /// Bandeau coloré à gauche de la carte (ex. gravité d'une alerte).
  final Color? stripe;

  /// Retard (ms) de l'animation d'apparition, pour un effet en cascade.
  final int delayMs;

  /// Dégradé de fond (remplace [color]).
  final Gradient? gradient;
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.stripe,
    this.delayMs = 0,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppRadius.card);
    final content = Padding(padding: padding, child: child);
    final card = Container(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? context.pal.surface) : null,
        gradient: gradient,
        borderRadius: radius,
        border: Border.all(color: context.pal.line),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: context.pal.primary.withAlpha(26),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: stripe == null
                ? content
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(width: 6, color: stripe),
                        Expanded(child: content),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
    // Apparition douce : fondu + léger glissement vers le haut.
    const base = 200;
    final total = base + delayMs;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delayMs / total, 1, curve: Curves.easeOutCubic),
      builder: (context, v, child) => Opacity(opacity: v, child: child),
      child: card,
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Pill(this.text, this.color, {super.key, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 24, 2, 10),
        child: Row(children: [
          Container(
            width: 4,
            height: 18,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: context.pal.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
              child: Text(text,
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: context.pal.textDark))),
          if (trailing != null) trailing!,
        ]),
      );
}

/// Fiche de données : une ligne = icône, libellé, valeur.
class DataSheet extends StatelessWidget {
  final List<(IconData, String, String)> rows;
  const DataSheet(this.rows, {super.key});

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: context.pal.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(children: [
                Icon(rows[i].$1, size: 18, color: context.pal.textGrey),
                const SizedBox(width: 10),
                Expanded(flex: 5, child: Text(rows[i].$2, style: TextStyle(fontSize: 14, color: context.pal.textGrey))),
                Expanded(
                    flex: 6,
                    child: Text(rows[i].$3,
                        textAlign: TextAlign.end,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: context.pal.textDark))),
              ]),
            ),
          ],
        ]),
      );
}

class KpiTile extends StatelessWidget {
  final IconData icon;
  final String value, label;
  final Color? color;

  /// Grande tuile pleine (fond coloré) pour la donnée principale.
  final bool filled;

  /// Tuile compacte (hauteur fixée par le parent).
  final bool compact;
  final int delayMs;

  /// Icône personnalisée (ex. tête de vache) à la place de [icon].
  final Widget? iconWidget;
  const KpiTile(
    this.icon,
    this.value,
    this.label, {
    super.key,
    this.color,
    this.filled = false,
    this.compact = false,
    this.delayMs = 0,
    this.iconWidget,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.pal.primary;
    final fg = filled ? Colors.white : context.pal.textDark;
    final sub = filled ? Colors.white.withAlpha(215) : context.pal.textGrey;
    final badgeSize = filled ? 52.0 : 40.0;
    final badge = Container(
      width: badgeSize,
      height: badgeSize,
      decoration: BoxDecoration(
        color: filled ? Colors.white.withAlpha(40) : c.withAlpha(30),
        borderRadius: BorderRadius.circular(filled ? 16 : 13),
      ),
      child: iconWidget ??
          Icon(icon, size: filled ? 28 : 22, color: filled ? Colors.white : c),
    );
    final valueStyle = TextStyle(
        fontSize: filled ? 34 : 20,
        fontWeight: FontWeight.w800,
        color: fg,
        height: 1.05);
    final n = int.tryParse(value);
    final valueText = n == null
        ? Text(value, maxLines: 1, style: valueStyle)
        : TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: n.toDouble()),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            builder: (context, v, _) =>
                Text('${v.round()}', maxLines: 1, style: valueStyle),
          );
    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        valueText,
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: filled ? 13 : 11.5, color: sub)),
      ],
    );
    return AppCard(
      delayMs: delayMs,
      gradient: filled ? context.pal.hero : null,
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 12 : 18,
        vertical: compact ? 0 : 16,
      ),
      child: Row(children: [
        badge,
        SizedBox(width: filled ? 16 : 12),
        Expanded(child: texts),
      ]),
    );
  }
}

class CowAvatar extends StatelessWidget {
  final Cow cow;
  final double size;
  const CowAvatar(this.cow, {super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.34),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              context.pal.primarySoft,
              context.pal.highlight.withAlpha(70),
            ],
          ),
        ),
        child: CowHeadIcon(size: size * 0.58, color: context.pal.primary),
      );
}

class PersonAvatar extends StatelessWidget {
  final String name;
  final double size;
  final bool dim;
  const PersonAvatar(this.name, {super.key, this.size = 46, this.dim = false});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: dim ? context.pal.line : null,
          gradient: dim
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [context.pal.primarySoft, context.pal.highlight.withAlpha(80)],
                ),
        ),
        child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
            style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w800, color: dim ? context.pal.textGrey : context.pal.primary)),
      );
}

class DonutChart extends StatelessWidget {
  final List<int> counts;
  const DonutChart(this.counts, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 124,
        height: 124,
        child: CustomPaint(
          painter: _DonutPainter(counts, context.pal.line),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${counts.fold<int>(0, (a, b) => a + b)}',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: context.pal.textDark, height: 1)),
              Text(AppStrings.dashboardCowCount,
                  style: TextStyle(fontSize: 12, color: context.pal.textGrey)),
            ]),
          ),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  final List<int> counts;
  _DonutPainter(this.counts, this.trackColor);
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(9);
    final total = counts.fold<int>(0, (a, b) => a + b);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..color = trackColor;
    if (total == 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, track);
      return;
    }
    var start = -math.pi / 2;
    for (var i = 0; i < counts.length; i++) {
      if (counts[i] == 0) continue;
      final sweep = counts[i] / total * math.pi * 2;
      final gap = counts.where((c) => c > 0).length > 1 ? 0.07 : 0.0;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.01),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16
          ..strokeCap = StrokeCap.round
          ..color = Appetite.values[i].color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter o) => o.counts != counts || o.trackColor != trackColor;
}
