import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/plans_service.dart';
import 'widgets.dart';

/// Couleur fixe de chaque formule (identique dans les graphiques).
Color saPlanColor(String code) => switch (code) {
      'basic' => const Color(0xFF4A90C2),
      'standard' => const Color(0xFF3FA66B),
      'premium' => const Color(0xFFD97706),
      _ => const Color(0xFF8B5E3C),
    };

String saPlanPrice(Plan plan) =>
    '${plan.priceMonthly.toStringAsFixed(plan.priceMonthly % 1 == 0 ? 0 : 2)} '
    '${plan.currency} / month';

/// Feuille « choisir une formule ». Renvoie le code choisi, ou null.
Future<String?> showPlanSheet(
  BuildContext context, {
  required List<Plan> plans,
  String? selected,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final p = sheetContext.pal;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Choose a plan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 14),
                for (final plan in plans) ...[
                  _PlanTile(
                    plan: plan,
                    selected: plan.code == selected,
                    onTap: () => Navigator.pop(sheetContext, plan.code),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    );

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final Plan plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = saPlanColor(plan.code);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      color: selected ? color.withAlpha(24) : p.surface,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withAlpha(34),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.workspace_premium_rounded, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.name,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  plan.limitsText,
                  style: TextStyle(fontSize: 12.5, color: p.textGrey),
                ),
                Text(
                  saPlanPrice(plan),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          if (selected) Icon(Icons.check_circle_rounded, color: color),
        ],
      ),
    );
  }
}

/// Champ « Plan » pour le formulaire d'ajout d'un admin : il charge les
/// formules, affiche la formule choisie avec ses limites, et ouvre la liste
/// au toucher.
class PlanField extends StatefulWidget {
  const PlanField({
    super.key,
    required this.onChanged,
    this.initialCode = 'basic',
  });

  final ValueChanged<String> onChanged;
  final String initialCode;

  @override
  State<PlanField> createState() => _PlanFieldState();
}

class _PlanFieldState extends State<PlanField> {
  List<Plan>? _plans;
  bool _failed = false;
  late String _code = widget.initialCode;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final plans = await PlansService.instance.listPlans();
      if (!mounted) return;
      setState(() => _plans = plans);
      if (plans.isNotEmpty && !plans.any((x) => x.code == _code)) {
        _code = plans.first.code;
        widget.onChanged(_code);
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open() async {
    final plans = _plans;
    if (plans == null || plans.isEmpty) return;
    final code = await showPlanSheet(context, plans: plans, selected: _code);
    if (code != null && mounted) {
      setState(() => _code = code);
      widget.onChanged(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (_failed) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Plans unavailable, try again'),
        ),
      );
    }
    final plans = _plans;
    if (plans == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: LinearProgressIndicator(),
      );
    }
    final current = plans.where((x) => x.code == _code).firstOrNull;
    final color = saPlanColor(_code);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.button),
      onTap: _open,
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Plan',
          suffixIcon: Icon(Icons.expand_more_rounded),
        ),
        child: Row(
          children: [
            Icon(Icons.workspace_premium_rounded, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    current?.name ?? _code,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: p.textDark,
                    ),
                  ),
                  if (current != null)
                    Text(
                      current.limitsText,
                      style: TextStyle(fontSize: 12, color: p.textGrey),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
