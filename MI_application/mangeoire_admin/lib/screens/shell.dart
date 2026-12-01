import 'package:flutter/material.dart';

import '../core/cow_icons.dart';
import '../core/sa_strings.dart';
import '../core/theme.dart';
import 'cows/cows_screen.dart';
import 'eleveurs/eleveurs_screen.dart';
import 'feeders/feeders_screen.dart';
import 'home/home_screen.dart';
import 'more/more_screen.dart';
import 'notifications/notifications_screen.dart';

class Shell extends StatefulWidget {
  Shell({super.key, this.onLogout});

  final Future<void> Function()? onLogout;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _selectedIndex = 0;

  List<_NavEntry> get _items => [
        _NavEntry(
            Icons.dashboard_outlined, Icons.dashboard_rounded, tr('Home')),
        _NavEntry(
          Icons.pets_outlined,
          Icons.pets_rounded,
          tr('Cows'),
          builder: (color, size) => CowHeadIcon(color: color, size: size),
        ),
        _NavEntry(
          Icons.notifications_none_rounded,
          Icons.notifications_rounded,
          tr('Notifications'),
        ),
        _NavEntry(Icons.sensors_outlined, Icons.sensors_rounded, tr('Feeders')),
        _NavEntry(Icons.groups_outlined, Icons.groups_rounded, tr('Farmers')),
        _NavEntry(
          Icons.person_outline_rounded,
          Icons.person_rounded,
          tr('Profile'),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          HomeScreen(
            onOpenCows: (_) => setState(() => _selectedIndex = 1),
            onLogout: widget.onLogout,
            isVisible: _selectedIndex == 0,
          ),
          CowsScreen(),
          NotificationsScreen(),
          FeedersScreen(),
          EleveursScreen(),
          MoreScreen(onLogout: widget.onLogout),
        ],
      ),
      // Barre flottante arrondie, sans animation.
      bottomNavigationBar: ListenableBuilder(
        listenable: SaLang.instance,
        builder: (context, _) => SafeArea(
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
                  child: Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        _NavItem(
                          item: _items[i],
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

class _NavEntry {
  _NavEntry(this.icon, this.selectedIcon, this.label, {this.builder});
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// Icône dessinée à la main (tête de vache).
  final Widget Function(Color color, double size)? builder;
}

class _NavItem extends StatelessWidget {
  _NavItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavEntry item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = selected ? Colors.white : Color(0xFFA7BFB0);
    final icon = item.builder != null
        ? item.builder!(fg, 24)
        : Icon(selected ? item.selectedIcon : item.icon, size: 20, color: fg);
    return Expanded(
      flex: selected ? 5 : 2,
      child: Semantics(
        button: true,
        selected: selected,
        label: item.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 48,
            margin: EdgeInsets.symmetric(horizontal: 1),
            padding: EdgeInsets.symmetric(horizontal: 4),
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
                icon,
                if (selected) ...[
                  SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item.label,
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
