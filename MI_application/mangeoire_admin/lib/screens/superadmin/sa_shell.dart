import 'package:flutter/material.dart';

import '../../core/sa_strings.dart';
import '../../core/theme.dart';
import 'sa_admins_screen.dart';
import 'sa_common.dart';
import 'sa_profile_screen.dart';
import 'sa_renewals_screen.dart';
import 'sa_stats_screen.dart';

/// Coque du super administrateur : Admins / Renouvellements / Stats / Profil.
/// Même barre flottante que l'app administrateur.
class SuperShell extends StatefulWidget {
  SuperShell({super.key, required this.onLogout});

  final Future<void> Function() onLogout;

  @override
  State<SuperShell> createState() => _SuperShellState();
}

class _SuperShellState extends State<SuperShell> {
  int _selectedIndex = 0;

  static final _icons = [
    (Icons.groups_outlined, Icons.groups_rounded),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded),
    (Icons.insights_outlined, Icons.insights_rounded),
    (Icons.person_outline_rounded, Icons.person_rounded),
  ];
  static const _labels = [
    'nav_admins',
    'nav_renewals',
    'nav_stats',
    'nav_profile',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          SaAdminsScreen(onLogout: widget.onLogout),
          SaRenewalsScreen(),
          SaStatsScreen(),
          SaProfileScreen(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            decoration: BoxDecoration(
              color: context.pal.navBg,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 90 : 40),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Padding(
                padding: EdgeInsets.all(6),
                child: SaLocalized(
                  builder: (context) => Row(
                    children: [
                      for (var i = 0; i < _icons.length; i++)
                        _NavItem(
                          icon: _icons[i].$1,
                          selectedIcon: _icons[i].$2,
                          label: saT(_labels[i]),
                          selected: i == _selectedIndex,
                          onTap: () => setState(() => _selectedIndex = i),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = selected ? Colors.white : Color(0xFFA7BFB0);
    return Expanded(
      flex: selected ? 5 : 2,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 48,
            margin: EdgeInsets.symmetric(horizontal: 2),
            padding: EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      colors: isDark
                          ? [Color(0xFF2F8F5B), Color(0xFF4DB57A)]
                          : [context.pal.primary, context.pal.accent],
                    )
                  : null,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? selectedIcon : icon, size: 22, color: fg),
                if (selected) ...[
                  SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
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
