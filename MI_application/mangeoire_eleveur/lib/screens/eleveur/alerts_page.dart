import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/nav.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/api.dart';
import '../../widgets/action_animation.dart';
import '../../widgets/carte.dart';
import '../../widgets/common.dart';
import '../../widgets/ico.dart';

(Color, Color) severityColors(Palette p, Severity s) => switch (s) {
      Severity.critical => (p.danger, p.dangerClair),
      Severity.warning => (p.alerte, p.alerteClair),
      Severity.info => (p.primaire, p.primaireClair),
    };

String actionLabel(BuildContext context, String action) =>
    context.t('action_$action');

/// Text of an alert: AI alerts are translated here, admin messages shown as typed.
String alertText(BuildContext context, AlertItem a) {
  if (a.type == 'appetite' && a.appetite != null) {
    return context
        .t('alert_appetite_${a.appetite!.name}', {'cow': a.cowId ?? ''});
  }
  return a.message;
}

class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key, this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  final _key = GlobalKey<AsyncBodyState<List<AlertItem>>>();
  final Set<String> _markingDone = {};

  static const _actionTypes = {'sell', 'weigh', 'butcher', 'vet'};

  Future<void> _markDone(AlertItem a) async {
    if (a.done || _markingDone.contains(a.id)) return;
    final confirmed = await confirmDialog(
      context,
      title: context.t('done_confirm_title'),
      message: context.t('done_confirm_msg'),
      confirmLabel: context.t('act_confirm'),
    );
    if (!confirmed || !mounted) return;

    setState(() => _markingDone.add(a.id));
    try {
      await FarmApi.instance.markAlertDone(a.id);
      await _key.currentState?.reload();
      if (!mounted) return;
      showMsg(context, context.t('done_sent'));
      await showActionAnimation(
        context,
        a.action!,
        title: context.t('act_title_${a.action}'),
      );
    } catch (e) {
      if (mounted) showMsg(context, errorText(context, e));
    } finally {
      if (mounted) setState(() => _markingDone.remove(a.id));
    }
  }

  Future<void> _open(AlertItem a) async {
    if (!a.read) {
      try {
        await FarmApi.instance.markAlertRead(a.id);
        _key.currentState?.reload();
        widget.onChanged?.call();
      } catch (_) {}
    }
    if (a.cowId != null) {
      await openCowById(a.cowId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AsyncBody<List<AlertItem>>(
        key: _key,
        load: () => FarmApi.instance.alerts(),
        builder: (context, list) {
          if (list.isEmpty) {
            return EmptyView(icon: 'nav_alerts', text: context.t('no_alerts'));
          }
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final a = list[i];
              final (fg, bg) = severityColors(p, a.severity);
              final canMarkDone =
                  a.cowId != null && _actionTypes.contains(a.action);
              return CarteDouce(
                onTap: () => _open(a),
                padding: EdgeInsets.zero,
                child: Stack(
                  children: [
                    IntrinsicHeight(
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 6,
                              decoration: BoxDecoration(
                                color: fg,
                                borderRadius:
                                    const BorderRadiusDirectional.horizontal(
                                        start: Radius.circular(AppRadius.card)),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                    14, 14, 14, canMarkDone ? 64 : 14),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Expanded(
                                          child: Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            children: [
                                              Pill(
                                                  context.t(
                                                      'severity_${a.severity.name}'),
                                                  color: fg,
                                                  background: bg,
                                                  icon: 'status_alert'),
                                              if (a.type == 'appetite')
                                                Pill(context.t('source_ai'),
                                                    color: p.texte2,
                                                    background: p.bordure,
                                                    icon: 'cube_3d'),
                                            ],
                                          ),
                                        ),
                                        if (!a.read)
                                          Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: p.primaire),
                                          ),
                                      ]),
                                      const SizedBox(height: 10),
                                      Text(alertText(context, a),
                                          style: const TextStyle(
                                              fontSize: 15.5, height: 1.35)),
                                      const SizedBox(height: 10),
                                      Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            if (a.cowId != null)
                                              Pill(a.cowId!,
                                                  color: p.primaire,
                                                  background: p.primaireClair,
                                                  icon: 'nav_animals'),
                                            if (a.action != null)
                                              Pill(
                                                  actionLabel(
                                                      context, a.action!),
                                                  color: p.alerte,
                                                  background: p.alerteClair),
                                            Text(formatDateTime(context, a.createdAt),
                                                style: TextStyle(
                                                    color: p.texte2,
                                                    fontSize: 12.5)),
                                          ]),
                                    ]),
                              ),
                            ),
                          ]),
                    ),
                    if (canMarkDone)
                      PositionedDirectional(
                        end: 14,
                        bottom: 14,
                        child: _doneButton(context, p, a),
                      ),
                  ],
                ),
              ).stagger(i);
            },
          );
        },
      ),
    );
  }

  Widget _doneButton(BuildContext context, Palette p, AlertItem a) {
    if (a.done) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {},
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: p.succesClair,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Ico('check', taille: 18, couleur: p.succes),
            const SizedBox(width: 6),
            Text(context.t('done_already'),
                style: TextStyle(
                    color: p.succes,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ]),
        ),
      );
    }

    final marking = _markingDone.contains(a.id);
    return Tooltip(
      message: context.t('done_tip'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: () {},
        child: Material(
          color: p.primaireClair,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: marking ? null : () => _markDone(a),
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: marking
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: p.primaire),
                      )
                    : Ico('check', taille: 20, couleur: p.primaire),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
