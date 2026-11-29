import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/cow_icons.dart';
import '../../core/sa_strings.dart';
import '../../core/theme.dart';
import '../../core/theme_reveal.dart';
import '../../services/api_client.dart';
import '../../widgets/app_dialog.dart';

/// Reconstruit son contenu quand la langue change.
class SaLocalized extends StatelessWidget {
  const SaLocalized({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: SaLang.instance,
        builder: (context, _) => builder(context),
      );
}

/// Barre du haut : logo + titre, bouton langue et bouton mode sombre.
PreferredSizeWidget saAppBar(
  BuildContext context,
  String title, {
  List<Widget> actions = const [],
}) => AppBar(
      titleSpacing: 20,
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: context.pal.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: CowHeadIcon(size: 22, color: context.onPrimary),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      actions: [
        ...actions,
        Builder(
          builder: (buttonContext) => IconButton(
            tooltip: saT('dark_mode'),
            icon: Icon(
              ThemeController.instance.isDark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_outlined,
            ),
            onPressed: () => ThemeReveal.toggle(buttonContext),
          ),
        ),
        const SizedBox(width: 6),
      ],
    );

String saFormatDate(DateTime? date) {
  if (date == null) return '—';
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

/// Message d'erreur lisible pour l'utilisateur.
String saErrorText(Object error) {
  if (error is ApiException) {
    if (error.isNetworkError) return saT('network_error');
    if (error.error == 'email_taken') return saT('email_taken');
    return error.message;
  }
  return saT('unknown_error');
}

void saSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

String saRandomPassword([int length = 12]) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';
  final random = Random.secure();
  return List.generate(length, (_) => alphabet[random.nextInt(alphabet.length)])
      .join();
}

/// Écran vide / erreur centré avec une icône ronde (comme « Aucune demande »).
class SaEmptyState extends StatelessWidget {
  const SaEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.onRetry,
    this.isError = false,
  });

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 70, 24, 24),
      child: Column(
        children: [
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              color: isError ? p.dangerSoft : p.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 46, color: isError ? p.danger : p.primary),
          ),
          const SizedBox(height: 20),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.45,
              color: isError ? p.warn : p.textGrey,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(160, 46),
              ),
              onPressed: onRetry,
              child: Text(saT('retry')),
            ),
          ],
        ],
      ),
    );
  }
}

/// Choix du nombre de mois (1 / 3 / 6 / 12).
Future<int?> saPickMonths(BuildContext context, {required String title}) =>
    showModalBottomSheet<int>(
      context: context,
      builder: (sheetContext) {
        final p = sheetContext.pal;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final months in const [1, 3, 6, 12])
                      ActionChip(
                        label: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Text(
                            months == 1
                                ? saT('one_month')
                                : saT('n_months', {'n': '$months'}),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        onPressed: () => Navigator.pop(sheetContext, months),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

/// Popup « à copier » : mot de passe temporaire, lien d'activation...
Future<void> saShowSecretDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String secret,
  String? hint,
}) =>
    showAppDialog<void>(
      context,
      builder: (dialogContext) {
        final p = dialogContext.pal;
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 380),
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(AppRadius.dialog),
                border: Border.all(color: p.primary.withAlpha(60)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: p.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.key_rounded, size: 28, color: p.primary),
                  ),
                  const SizedBox(height: 14),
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
                    style: TextStyle(fontSize: 13.5, height: 1.5, color: p.textGrey),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                    ),
                    child: SelectableText(
                      secret,
                      textDirection: TextDirection.ltr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: p.primary,
                      ),
                    ),
                  ),
                  if (hint != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: p.warn),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: Text(saT('copy')),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: secret));
                            if (dialogContext.mounted) {
                              saSnack(dialogContext, saT('copied'));
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                          ),
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(saT('close')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

/// Confirmation avec les libellés traduits.
Future<bool> saConfirm(
  BuildContext context, {
  required ConfirmKind kind,
  required String title,
  required String message,
  required String confirmLabel,
  String? detail,
}) =>
    showConfirmDialog(
      context,
      kind: kind,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: saT('cancel'),
      detail: detail,
    );
