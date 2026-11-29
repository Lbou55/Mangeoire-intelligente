import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/theme_reveal.dart';
import '../../services/api_client.dart';
import '../../services/session.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/widgets.dart';
import '../../widgets/loading.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key, this.onLogout});

  final Future<void> Function()? onLogout;

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  final _messageController = TextEditingController();

  Map<String, dynamic>? _subscription;
  String? _errorMessage;
  String? _renewalError;
  String? _renewalSuccess;
  bool _isLoading = true;
  bool _isRequestingRenewal = false;

  @override
  void initState() {
    super.initState();
    _loadSubscription();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadSubscription() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final raw = await ApiClient.instance.get<Map<String, dynamic>>(
        '/subscription/me',
      );
      // Le serveur renvoie `active` (bool) ; on en déduit le libellé de statut.
      final result = <String, dynamic>{
        ...raw,
        'status': raw['status'] ?? (raw['active'] == false ? 'expired' : 'active'),
      };
      final status = result['status'];
      final expiresAt = result['expires_at'];
      final daysLeft = result['days_left'];
      if (status is! String ||
          !result.containsKey('expires_at') ||
          !result.containsKey('days_left') ||
          (expiresAt != null && expiresAt is! String) ||
          (daysLeft != null && daysLeft is! num)) {
        throw const FormatException('Invalid subscription response.');
      }
      if (expiresAt is String && DateTime.tryParse(expiresAt) == null) {
        throw const FormatException('Invalid subscription expiry.');
      }
      if (mounted) setState(() => _subscription = result);
    } on ApiException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } on FormatException {
      if (mounted) {
        setState(
          () => _errorMessage = AppStrings.subscriptionLoadError,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _requestRenewal() async {
    if (_isRequestingRenewal) return;
    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.send,
      title: 'Send renewal request?',
      message:
          'Your request, together with your message, will be sent to the administrator so they can renew your subscription.',
      confirmLabel: 'Send request',
    );
    if (!ok || !mounted) return;
    setState(() {
      _isRequestingRenewal = true;
      _renewalError = null;
      _renewalSuccess = null;
    });

    final message = _messageController.text.trim();
    try {
      await ApiClient.instance.post<Object?>(
        '/subscription/requests',
        body: message.isEmpty ? const {} : {'note': message},
      );
      if (mounted) {
        setState(() => _renewalSuccess = AppStrings.renewalRequested);
      }
    } on ApiException catch (error) {
      final message = switch (error.statusCode) {
        409 => AppStrings.renewalPending,
        400 when error.error == 'request_pending' => AppStrings.renewalPending,
        _ => error.isNetworkError ? AppStrings.networkError : error.message,
      };
      if (mounted) setState(() => _renewalError = message);
    } finally {
      if (mounted) setState(() => _isRequestingRenewal = false);
    }
  }

  String _expiryText(Object? value) {
    if (value is! String) return AppStrings.expirationUnavailable;
    final date = DateTime.parse(value).toLocal();
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _statusText(Object? value) {
    if (value is! String || value.isEmpty) return '—';
    return '${value[0].toUpperCase()}${value.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.instance.currentUser.value;
    final name = user?['name'];
    final email = user?['email'];
    final subscription = _subscription;
    final daysLeft = subscription?['days_left'];
    final p = context.pal;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: RefreshIndicator(
        onRefresh: _loadSubscription,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            _ProfileHeader(
              name: name is String ? name : '',
              email: email is String ? email : '',
            ),
            // 1) Abonnement (avant l'apparence).
            const SectionTitle('Subscription'),
            if (_isLoading && subscription == null)
              const Shimmer(child: SkeletonCard(height: 120))
            else if (_errorMessage != null && subscription == null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.warn),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loadSubscription,
                      child: const Text(AppStrings.retry),
                    ),
                  ],
                ),
              )
            else if (subscription != null)
              DataSheet([
                (
                  Icons.workspace_premium_outlined,
                  AppStrings.subscriptionStatusLabel,
                  _statusText(subscription['status']),
                ),
                (
                  Icons.event_outlined,
                  AppStrings.renewalExpiryLabel,
                  _expiryText(subscription['expires_at']),
                ),
                (
                  Icons.timelapse_rounded,
                  AppStrings.daysLeftLabel,
                  daysLeft is num ? '${daysLeft.toInt()}' : '—',
                ),
              ]),
            if (_errorMessage != null && subscription != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: p.warn),
                ),
              ),
            const SizedBox(height: 14),
            AppCard(
              delayMs: 120,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: p.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.autorenew_rounded,
                            size: 20, color: p.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Renew your subscription',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: p.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _messageController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: AppStrings.renewalMessageLabel,
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_renewalError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _renewalError!,
                      style: TextStyle(color: p.warn),
                    ),
                  ],
                  if (_renewalSuccess != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _renewalSuccess!,
                      style: TextStyle(
                        color: p.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _isRequestingRenewal ? null : _requestRenewal,
                    icon: _isRequestingRenewal
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.onPrimary,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 19),
                    label: const Text(AppStrings.requestRenewal),
                  ),
                ],
              ),
            ),
            // 2) Apparence.
            const SectionTitle('Appearance'),
            const _ThemeToggleCard(),
          ],
        ),
      ),
    );
  }
}

/// Mode clair / sombre : le bouton lance l'animation « nuit » depuis lui-même
/// (le choix est sauvegardé sur l'appareil).
class _ThemeToggleCard extends StatelessWidget {
  const _ThemeToggleCard();

  @override
  Widget build(BuildContext context) {
    final controller = ThemeController.instance;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final dark = controller.isDark;
        final p = context.pal;
        return AppCard(
          delayMs: 160,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                transitionBuilder: (child, animation) => RotationTransition(
                  turns: Tween<double>(begin: 0.75, end: 1).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: Icon(
                  dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  key: ValueKey(dark),
                  size: 26,
                  color: dark ? p.accent : p.secondary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dark mode',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: p.textDark,
                      ),
                    ),
                    Text(
                      dark ? 'Night is on' : 'Light is on',
                      style: TextStyle(fontSize: 12.5, color: p.textGrey),
                    ),
                  ],
                ),
              ),
              Builder(
                builder: (buttonContext) => GestureDetector(
                  onTap: () => ThemeReveal.toggle(buttonContext),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    width: 78,
                    height: 42,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF1E3A2B)
                          : const Color(0xFFBFE3C8),
                      borderRadius: BorderRadius.circular(21),
                    ),
                    child: AnimatedAlign(
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutBack,
                      alignment:
                          dark ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFFE6F2E9)
                              : const Color(0xFFFFC857),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          dark
                              ? Icons.nightlight_round
                              : Icons.wb_sunny_rounded,
                          size: 19,
                          color: dark
                              ? const Color(0xFF1E3A2B)
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// En-tête du profil : avatar, nom, e-mail et rôle.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.name, required this.email});

  final String name;
  final String email;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? 'A' : name[0].toUpperCase();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      decoration: BoxDecoration(
        gradient: context.pal.header,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Container(
            width: 78,
            height: 78,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(36),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Colors.white.withAlpha(90), width: 2),
            ),
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            name.isEmpty ? 'Admin' : name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              email,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withAlpha(200),
                fontSize: 13.5,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(30),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified_user_rounded,
                    size: 16, color: Colors.white),
                SizedBox(width: 6),
                Text(
                  'Administrator',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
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
