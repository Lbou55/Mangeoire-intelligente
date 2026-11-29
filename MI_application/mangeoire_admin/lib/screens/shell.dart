import 'package:flutter/material.dart';

import '../core/cow_icons.dart';
import '../core/theme.dart';
import 'cows/cows_screen.dart';
import 'eleveurs/eleveurs_screen.dart';
import 'feeders/feeders_screen.dart';
import 'home/home_screen.dart';
import 'more/more_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key, this.onLogout});

  final Future<void> Function()? onLogout;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _selectedIndex = 0;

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
          ),
          const CowsScreen(),
          const FeedersScreen(),
          const EleveursScreen(),
          MoreScreen(onLogout: widget.onLogout),
        ],
      ),
      // Barre flottante arrondie, sans animation.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Container(
            decoration: BoxDecoration(
              color: context.pal.navBg,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 90 : 40),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Padding(
                padding: const EdgeInsets.all(6),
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
    );
  }
}

class _NavEntry {
  const _NavEntry(this.icon, this.selectedIcon, this.label, {this.builder});
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// Icône dessinée à la main (tête de vache).
  final Widget Function(Color color, double size)? builder;
}

final _items = [
  const _NavEntry(Icons.dashboard_outlined, Icons.dashboard_rounded, 'Home'),
  _NavEntry(
    Icons.pets_outlined,
    Icons.pets_rounded,
    'Cows',
    builder: (color, size) => CowHeadIcon(color: color, size: size),
  ),
  const _NavEntry(Icons.sensors_outlined, Icons.sensors_rounded, 'Feeders'),
  const _NavEntry(Icons.groups_outlined, Icons.groups_rounded, 'Farmers'),
  const _NavEntry(
      Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
];

class _NavItem extends StatelessWidget {
  const _NavItem({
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
    final fg = selected ? Colors.white : const Color(0xFFA7BFB0);
    final icon = item.builder != null
        ? item.builder!(fg, 24)
        : Icon(selected ? item.selectedIcon : item.icon, size: 22, color: fg);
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
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      colors: isDark
                          ? const [Color(0xFF2F8F5B), Color(0xFF4DB57A)]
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
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item.label,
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
