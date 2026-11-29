import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Type d'action : décide de la couleur et de l'icône du popup.
enum ConfirmKind { add, edit, delete, send, logout }

extension on ConfirmKind {
  IconData get icon => switch (this) {
        ConfirmKind.add => Icons.add_circle_outline_rounded,
        ConfirmKind.edit => Icons.edit_outlined,
        ConfirmKind.delete => Icons.delete_outline_rounded,
        ConfirmKind.send => Icons.send_rounded,
        ConfirmKind.logout => Icons.logout_rounded,
      };

  bool get isDanger => this == ConfirmKind.delete || this == ConfirmKind.logout;

  Color color(AppPalette p) => switch (this) {
        ConfirmKind.add => p.primary,
        ConfirmKind.edit => p.secondary,
        ConfirmKind.send => p.primary,
        ConfirmKind.delete || ConfirmKind.logout => p.danger,
      };
}

/// Ouvre un popup (sans animation : apparition instantanée).
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black54,
      transitionDuration: Duration.zero,
      pageBuilder: (dialogContext, _, __) => builder(dialogContext),
    );

/// Popup de confirmation unique pour toute l'app (ajout, modification,
/// suppression, envoi, déconnexion). Renvoie `true` si l'utilisateur confirme.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required ConfirmKind kind,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  String? detail,
}) async {
  final result = await showAppDialog<bool>(
    context,
    builder: (dialogContext) => _ConfirmDialog(
      kind: kind,
      title: title,
      message: message,
      detail: detail,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    ),
  );
  return result ?? false;
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    required this.kind,
    required this.title,
    required this.message,
    required this.detail,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final ConfirmKind kind;
  final String title;
  final String message;
  final String? detail;
  final String confirmLabel;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = kind.color(p);
    final onColor = Theme.of(context).brightness == Brightness.dark && !kind.isDanger
        ? const Color(0xFF07140D)
        : Colors.white;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          margin: const EdgeInsets.symmetric(horizontal: 28),
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(AppRadius.dialog),
            border: Border.all(color: color.withAlpha(60)),
            boxShadow: [
              BoxShadow(
                color: color.withAlpha(40),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    color: color.withAlpha(30),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(kind.icon, size: 32, color: color),
                ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: p.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: p.textGrey,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: color.withAlpha(24),
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                  ),
                  child: Text(
                    detail!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(cancelLabel),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: onColor,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.pop(context, true),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(confirmLabel, maxLines: 1),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Demande confirmation puis déconnecte (même popup rouge partout).
Future<void> confirmAndLogout(
  BuildContext context,
  Future<void> Function()? onLogout,
) async {
  if (onLogout == null) return;
  final ok = await showConfirmDialog(
    context,
    kind: ConfirmKind.logout,
    title: 'Log out?',
    message:
        'You will be signed out on this device and will need to sign in again.',
    confirmLabel: 'Log out',
  );
  if (ok) await onLogout();
}
