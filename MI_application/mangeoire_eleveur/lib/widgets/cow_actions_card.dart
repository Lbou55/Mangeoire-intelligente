import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'action_animation.dart';
import 'carte.dart';
import 'common.dart' show showMsg;
import 'ico.dart';

/// Four action buttons (sell / weigh / butcher / vet) + a Confirm button.
/// Confirm plays the matching animation (same as the admin app).
class CowActionsCard extends StatefulWidget {
  const CowActionsCard({super.key, this.onConfirmed});

  /// Called after the animation, with the chosen action
  /// ('sell' | 'weigh' | 'butcher' | 'vet').
  final void Function(String action)? onConfirmed;

  @override
  State<CowActionsCard> createState() => _CowActionsCardState();
}

class _CowActionsCardState extends State<CowActionsCard> {
  static const _actions = ['sell', 'weigh', 'butcher', 'vet'];
  static const _icons = {
    'sell': 'sell',
    'weigh': 'weigh',
    'butcher': 'butcher',
    'vet': 'vet',
  };

  String? _selected;
  bool _playing = false;

  Future<void> _confirm() async {
    final a = _selected;
    if (a == null) {
      showMsg(context, context.t('act_pick_first'));
      return;
    }
    setState(() => _playing = true);
    await showActionAnimation(context, a, title: context.t('act_title_$a'));
    if (!mounted) return;
    setState(() {
      _playing = false;
      _selected = null;
    });
    widget.onConfirmed?.call(a);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return CarteDouce(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (final a in _actions) ...[
                Expanded(child: _tile(context, p, a)),
                if (a != _actions.last) const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _selected == null || _playing ? null : _confirm,
            icon: const Ico('check', taille: 20, couleur: Colors.white),
            label: Text(context.t('act_confirm')),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, Palette p, String a) {
    final on = _selected == a;
    return GestureDetector(
      onTap: _playing ? null : () => setState(() => _selected = on ? null : a),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: on ? p.primaireClair : p.carte,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(
              color: on ? p.primaire : p.bordure, width: on ? 1.6 : 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Ico(_icons[a]!, taille: 26, couleur: on ? p.primaire : p.texte2),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                context.t('action_$a'),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: on ? p.primaire : p.texte,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
