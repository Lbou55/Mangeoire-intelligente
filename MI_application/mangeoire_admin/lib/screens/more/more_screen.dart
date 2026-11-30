import '../../core/sa_strings.dart';
import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/theme_reveal.dart';
import '../../services/api_client.dart';
import '../../services/session.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/language_switch.dart';
import '../../widgets/widgets.dart';
import '../../widgets/loading.dart';

class MoreScreen extends StatefulWidget {
  MoreScreen({super.key, this.onLogout});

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
        'status':
            raw['status'] ?? (raw['active'] == false ? 'expired' : 'active'),
      };
      final status = result['status'];
      final expiresAt = result['expires_at'];
      final daysLeft = result['days_left'];
      if (status is! String ||
          !result.containsKey('expires_at') ||
          !result.containsKey('days_left') ||
          (expiresAt != null && expiresAt is! String) ||
          (daysLeft != null && daysLeft is! num)) {
        throw FormatException('Invalid subscription response.');
      }
      if (expiresAt is String && DateTime.tryParse(expiresAt) == null) {
        throw FormatException('Invalid subscription expiry.');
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
      title: tr('Send renewal request?'),
      message: tr(
          'Your request, together with your message, will be sent to the administrator so they can renew your subscription.'),
      confirmLabel: tr('Send request'),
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
        body: message.isEmpty ? {} : {'note': message},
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
      appBar: AppBar(title: Text(tr('Profile'))),
      body: RefreshIndicator(
        onRefresh: _loadSubscription,
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            _ProfileHeader(
              name: name is String ? name : '',
              email: email is String ? email : '',
            ),
            // 1) Abonnement (avant l'apparence).
            SectionTitle(tr('Subscription')),
            if (_isLoading && subscription == null)
              Shimmer(child: SkeletonCard(height: 120))
            else if (_errorMessage != null && subscription == null)
              Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.warn),
                    ),
                    SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loadSubscription,
                      child: Text(AppStrings.retry),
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
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: p.warn),
                ),
              ),
            SizedBox(height: 14),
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
                          tr('Renew your subscription'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: p.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  TextField(
                    controller: _messageController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: AppStrings.renewalMessageLabel,
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_renewalError != null) ...[
                    SizedBox(height: 12),
                    Text(
                      _renewalError!,
                      style: TextStyle(color: p.warn),
                    ),
                  ],
                  if (_renewalSuccess != null) ...[
                    SizedBox(height: 12),
                    Text(
                      _renewalSuccess!,
                      style: TextStyle(
                        color: p.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  SizedBox(height: 14),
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
                        : Icon(Icons.send_rounded, size: 19),
                    label: Text(AppStrings.requestRenewal),
                  ),
                ],
              ),
            ),
            // 2) Apparence.
            SectionTitle(tr('Appearance')),
            _ThemeToggleCard(),
          ],
        ),
      ),
    );
  }
}

/// Mode clair / sombre : le bouton lance l'animation « nuit » depuis lui-même
/// (le choix est sauvegardé sur l'appareil).
class _ThemeToggleCard extends StatelessWidget {
  _ThemeToggleCard();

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
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AnimatedSwitcher(
                    duration: Duration(milliseconds: 450),
                    transitionBuilder: (child, animation) => RotationTransition(
                      turns:
                          Tween<double>(begin: 0.75, end: 1).animate(animation),
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Icon(
                      dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                      key: ValueKey(dark),
                      size: 26,
                      color: dark ? p.accent : p.secondary,
                    ),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Dark mode'),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: p.textDark,
                          ),
                        ),
                        Text(
                          dark ? tr('Night is on') : tr('Light is on'),
                          style: TextStyle(fontSize: 12.5, color: p.textGrey),
                        ),
                      ],
                    ),
                  ),
                  Builder(
                    builder: (buttonContext) => GestureDetector(
                      onTap: () => ThemeReveal.toggle(buttonContext),
                      child: AnimatedContainer(
                        duration: Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        width: 78,
                        height: 42,
                        padding: EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: dark ? Color(0xFF1E3A2B) : Color(0xFFBFE3C8),
                          borderRadius: BorderRadius.circular(21),
                        ),
                        child: AnimatedAlign(
                          duration: Duration(milliseconds: 350),
                          curve: Curves.easeOutBack,
                          alignment: dark
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color:
                                  dark ? Color(0xFFE6F2E9) : Color(0xFFFFC857),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              dark
                                  ? Icons.nightlight_round
                                  : Icons.wb_sunny_rounded,
                              size: 19,
                              color: dark ? Color(0xFF1E3A2B) : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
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
                      SizedBox(width: 12),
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
            ],
          ),
        );
      },
    );
  }
}

/// En-tête du profil : avatar, nom, e-mail et rôle.
class _ProfileHeader extends StatelessWidget {
  _ProfileHeader({required this.name, required this.email});

  final String name;
  final String email;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? 'A' : name[0].toUpperCase();
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, 24, 20, 22),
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
              style: TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: 14),
          Text(
            name.isEmpty ? tr('Admin') : name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (email.isNotEmpty) ...[
            SizedBox(height: 4),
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
          SizedBox(height: 12),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(30),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified_user_rounded,
                    size: 16, color: Colors.white),
                SizedBox(width: 6),
                Text(
                  tr('Administrator'),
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
