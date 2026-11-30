import 'package:flutter/material.dart';

import '../../core/sa_strings.dart';
import '../../core/theme.dart';
import '../../core/theme_reveal.dart';
import '../../services/session.dart';
import '../../widgets/language_switch.dart';
import '../../widgets/widgets.dart';
import 'sa_change_password_screen.dart';
import 'sa_common.dart';

class SaProfileScreen extends StatelessWidget {
  SaProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => SaLocalized(builder: _build);

  Widget _build(BuildContext context) {
    final p = context.pal;
    final user = Session.instance.currentUser.value;
    final name = user?['name'];
    final email = user?['email'];
    final displayName =
        name is String && name.isNotEmpty ? name : tr('Super Admin');

    return Scaffold(
      appBar: saAppBar(context, saT('profile_title')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 110),
        children: [
          AppCard(
            padding: EdgeInsets.all(18),
            child: Row(
              children: [
                PersonAvatar(displayName, size: 68),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: p.textDark,
                        ),
                      ),
                      if (email is String)
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(fontSize: 13, color: p.textGrey),
                        ),
                      SizedBox(height: 8),
                      Pill(saT('role_super'), p.primary,
                          icon: Icons.verified_user_rounded),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SectionTitle(saT('settings')),
          AppCard(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SettingRow(
                  icon: Icons.dark_mode_outlined,
                  label: saT('dark_mode'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Builder(
                        builder: (switchContext) => Switch(
                          value: ThemeController.instance.isDark,
                          onChanged: (_) => ThemeReveal.toggle(switchContext),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1, color: p.line),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.language_rounded, color: p.textGrey),
                        const SizedBox(width: 12),
                        Text(
                          saT('language'),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: p.textDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: const LanguageSwitch(),
                    ),
                  ],
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1, color: p.line),
                ),
                _SettingRow(
                  icon: Icons.lock_outline_rounded,
                  label: saT('change_pwd'),
                  trailing: Icon(
                    SaLang.instance.isAr
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    color: p.textGrey,
                  ),
                  onTap: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SaChangePasswordScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  _SettingRow({
    required this.icon,
    required this.label,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: Row(
        children: [
          Icon(icon, size: 22, color: p.primary),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.textDark,
              ),
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}
