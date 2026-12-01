import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'common.dart';
import 'ico.dart';

class ShellTab {
  const ShellTab(this.icon, this.labelKey, {this.badge = 0});
  final String icon;
  final String labelKey;
  final int badge;
}

/// App bar (logo, title, language, theme) + floating rounded bottom bar
/// (admin-app style, in blue). Used by the éleveur shell.
class ShellFrame extends StatelessWidget {
  const ShellFrame({
    super.key,
    required this.tabs,
    required this.index,
    required this.onSelect,
    required this.body,
  });

  final List<ShellTab> tabs;
  final int index;
  final ValueChanged<int> onSelect;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final p = Palette.of(context);
    return Scaffold(
      // Home draws its own wave header; other tabs get a plain title.
      appBar: index == 0
          ? null
          : AppBar(
              scrolledUnderElevation: 0,
              titleSpacing: 20,
              title: Text(
                context.t(tabs[index].labelKey),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
            ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(key: ValueKey<int>(index), child: body),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            decoration: BoxDecoration(
              color: p.navBg,
              borderRadius: BorderRadius.circular(AppRadius.sheet),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(dark ? 90 : 40),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++)
                  _NavItem(
                    tab: tabs[i],
                    label: context.t(tabs[i].labelKey),
                    selected: i == index,
                    onTap: () => onSelect(i),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ShellTab tab;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final fg = selected ? Colors.white : p.navIdle;
    Widget icon = Ico(tab.icon, taille: 22, couleur: fg);
    if (tab.badge > 0) {
      icon = Badge(
        backgroundColor: kNotifRed,
        label: Text(
          tab.badge > 99 ? '99+' : formatNumber(context, tab.badge),
        ),
        child: icon,
      );
    }
    return Expanded(
      flex: selected ? 5 : 2,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(colors: [p.primaire, p.accent])
                  : null,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                if (selected) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
