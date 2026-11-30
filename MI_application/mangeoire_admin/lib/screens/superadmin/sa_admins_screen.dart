import 'package:flutter/material.dart';

import '../../core/sa_strings.dart';
import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../services/plans_service.dart';
import '../../services/superadmin_service.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/loading.dart';
import '../../widgets/plan_picker.dart';
import '../../widgets/widgets.dart';
import 'sa_add_admin_screen.dart';
import 'sa_common.dart';

enum _Filter { all, accepted, pending }

class SaAdminsScreen extends StatefulWidget {
  SaAdminsScreen({super.key, required this.onLogout});

  final Future<void> Function() onLogout;

  @override
  State<SaAdminsScreen> createState() => _SaAdminsScreenState();
}

class _SaAdminsScreenState extends State<SaAdminsScreen> {
  List<SaAdmin>? _admins;
  String? _error;
  bool _loading = true;
  _Filter _filter = _Filter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final admins = await SuperadminService.instance.listAdmins();
      if (mounted) setState(() => _admins = admins);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = saErrorText(error));
    } on FormatException {
      if (mounted) setState(() => _error = saT('unknown_error'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => SaAddAdminScreen()),
    );
    if (created == true && mounted) await _load();
  }

  Future<void> _open(SaAdmin admin) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AdminSheet(admin: admin),
    );
    if (changed == true && mounted) await _load();
  }

  List<SaAdmin> get _visible {
    final all = _admins ?? <SaAdmin>[];
    return switch (_filter) {
      _Filter.all => all,
      _Filter.accepted => all.where((a) => !a.isPending).toList(),
      _Filter.pending => all.where((a) => a.isPending).toList(),
    };
  }

  @override
  Widget build(BuildContext context) => SaLocalized(builder: _buildBody);

  Widget _buildBody(BuildContext context) {
    final admins = _admins ?? <SaAdmin>[];
    final accepted = admins.where((a) => !a.isPending).length;
    final pending = admins.where((a) => a.isPending).length;
    final visible = _visible;

    return Scaffold(
      appBar: saAppBar(
        context,
        saT('admins_title'),
        actions: [
          IconButton(
            tooltip: saT('logout'),
            icon: Icon(Icons.logout_rounded),
            onPressed: () async {
              final ok = await saConfirm(
                context,
                kind: ConfirmKind.logout,
                title: saT('logout_title'),
                message: saT('logout_msg'),
                confirmLabel: saT('logout'),
              );
              if (ok) await widget.onLogout();
            },
          ),
          SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: context.pal.primary,
        foregroundColor: context.onPrimary,
        icon: Icon(Icons.add_rounded),
        label: Text(
          saT('add_admin'),
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        onPressed: _add,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 4, 20, 110),
          children: [
            if (_loading && _admins == null)
              SkeletonList()
            else if (_error != null && _admins == null)
              SaEmptyState(
                icon: Icons.cloud_off_rounded,
                message: _error!,
                isError: true,
                onRetry: _load,
              )
            else ...[
              _SummaryCard(accepted: accepted, pending: pending),
              SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final (filter, key) in [
                    (_Filter.all, 'filter_all'),
                    (_Filter.accepted, 'filter_accepted'),
                    (_Filter.pending, 'filter_pending'),
                  ])
                    ChoiceChip(
                      label: Text(saT(key)),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ],
              ),
              SizedBox(height: 14),
              if (visible.isEmpty)
                SaEmptyState(
                  icon: Icons.groups_outlined,
                  message: saT('no_admins'),
                )
              else
                for (var i = 0; i < visible.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: _AdminCard(
                      admin: visible[i],
                      delayMs: (i < 8 ? i : 8) * 45,
                      onTap: () => _open(visible[i]),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  _SummaryCard({required this.accepted, required this.pending});

  final int accepted;
  final int pending;

  @override
  Widget build(BuildContext context) {
    Widget cell(int value, String label) => Expanded(
          child: Column(
            children: [
              Text(
                '$value',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 13),
              ),
            ],
          ),
        );
    return AppCard(
      gradient: context.pal.hero,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 22),
      child: IntrinsicHeight(
        child: Row(
          children: [
            cell(accepted, saT('admins_accepted')),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: Colors.white.withAlpha(70),
            ),
            cell(pending, saT('admins_pending')),
          ],
        ),
      ),
    );
  }
}

class _AdminCard extends StatelessWidget {
  _AdminCard({
    required this.admin,
    required this.onTap,
    this.delayMs = 0,
  });

  final SaAdmin admin;
  final VoidCallback onTap;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return AppCard(
      delayMs: delayMs,
      onTap: onTap,
      padding: EdgeInsets.all(14),
      child: Row(
        children: [
          PersonAvatar(admin.name, size: 54),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  admin.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: p.textDark,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  admin.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 12.5, color: p.textGrey),
                ),
                SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    saStatusPill(context, admin),
                    if (admin.planCode != null)
                      Pill(
                        _planLabel(admin.planCode!),
                        saPlanColor(admin.planCode!),
                        icon: Icons.workspace_premium_outlined,
                      ),
                    if (!admin.isPending && admin.expiresAt != null)
                      Pill(
                        saT('until', {'d': saFormatDate(admin.expiresAt)}),
                        admin.isExpired ? p.danger : p.primary,
                        icon: Icons.event_rounded,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _planLabel(String code) =>
    code.isEmpty ? code : '${code[0].toUpperCase()}${code.substring(1)}';

Widget saStatusPill(BuildContext context, SaAdmin admin) {
  final p = context.pal;
  if (admin.isPending) {
    return Pill(saT('status_pending'), p.warn, icon: Icons.hourglass_top_rounded);
  }
  if (admin.isSuspended) {
    return Pill(saT('status_suspended'), p.danger, icon: Icons.block_rounded);
  }
  if (admin.isExpired) {
    return Pill(saT('status_expired'), p.danger, icon: Icons.event_busy_rounded);
  }
  return Pill(saT('status_accepted'), p.accent, icon: Icons.verified_user_outlined);
}

/// Détail + actions d'un admin.
class _AdminSheet extends StatefulWidget {
  _AdminSheet({required this.admin});

  final SaAdmin admin;

  @override
  State<_AdminSheet> createState() => _AdminSheetState();
}

class _AdminSheetState extends State<_AdminSheet> {
  bool _busy = false;

  SaAdmin get admin => widget.admin;

  /// Lance une action ; `true` si elle a réussi (le parent recharge la liste).
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) saSnack(context, saErrorText(error));
    } on FormatException {
      if (mounted) saSnack(context, saT('unknown_error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _renew() async {
    final List<Plan> plans;
    try {
      plans = await PlansService.instance.listPlans();
    } on ApiException catch (error) {
      if (mounted) saSnack(context, saErrorText(error));
      return;
    } on FormatException {
      if (mounted) saSnack(context, saT('unknown_error'));
      return;
    }
    if (!mounted) return;
    if (plans.isEmpty) {
      saSnack(context, saT('no_plans'));
      return;
    }
    final planCode = await showPlanSheet(
      context,
      plans: plans,
      selected: admin.planCode,
    );
    if (planCode == null || !mounted) return;
    final months = await saPickMonths(context, title: saT('renew_for'));
    if (months == null || !mounted) return;
    await _run(() async {
      await SuperadminService.instance.renewAdmin(
        admin.id,
        months,
        planCode: planCode,
      );
      if (!mounted) return;
      saSnack(context, saT('renewed_ok'));
      Navigator.pop(context, true);
    });
  }

  Future<void> _resetPassword() async {
    final ok = await saConfirm(
      context,
      kind: ConfirmKind.edit,
      title: saT('reset_pwd_title'),
      message: saT('reset_pwd_msg'),
      confirmLabel: saT('reset_pwd'),
      detail: admin.email,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      final password = await SuperadminService.instance.resetPassword(admin.id);
      if (!mounted) return;
      await saShowSecretDialog(
        context,
        title: saT('temp_pwd'),
        message: admin.email,
        secret: password,
        hint: saT('temp_pwd_hint'),
      );
      if (mounted) Navigator.pop(context, true);
    });
  }

  Future<void> _resend() async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordPromptDialog(initial: saRandomPassword()),
    );
    if (password == null || !mounted) return;
    await _run(() async {
      final result = await SuperadminService.instance.resendInvite(admin.id, password);
      if (!mounted) return;
      final url = result['accept_url'];
      if (result['email_sent'] != true && url is String) {
        await saShowSecretDialog(
          context,
          title: saT('resend_title'),
          message: saT('email_not_sent'),
          secret: url,
        );
      } else {
        saSnack(context, saT('email_sent_to', {'e': admin.email}));
      }
      if (mounted) Navigator.pop(context, true);
    });
  }

  Future<void> _delete() async {
    final ok = await saConfirm(
      context,
      kind: ConfirmKind.delete,
      title: saT('delete_title'),
      message: admin.isPending ? saT('delete_pending_msg') : saT('delete_msg'),
      confirmLabel: saT('delete'),
      detail: admin.email,
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await SuperadminService.instance.deleteAdmin(admin);
      if (!mounted) return;
      saSnack(context, saT('deleted_ok'));
      Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) => SaLocalized(builder: _buildContent);

  Widget _buildContent(BuildContext context) {
    final p = context.pal;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PersonAvatar(admin.name, size: 56),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        admin.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: p.textDark,
                        ),
                      ),
                      Text(
                        admin.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 13, color: p.textGrey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 14),
            DataSheet([
              (
                Icons.verified_user_outlined,
                saT('status'),
                admin.isPending
                    ? saT('status_pending')
                    : admin.isSuspended
                        ? saT('status_suspended')
                        : admin.isExpired
                            ? saT('status_expired')
                            : saT('status_accepted'),
              ),
              (
                Icons.event_rounded,
                saT('expires_on'),
                admin.expiresAt == null
                    ? saT('no_expiry')
                    : saFormatDate(admin.expiresAt),
              ),
              (
                Icons.login_rounded,
                saT('last_login'),
                admin.lastLoginAt == null
                    ? '—'
                    : saFormatDate(admin.lastLoginAt),
              ),
              if (admin.phone != null)
                (Icons.phone_outlined, saT('phone'), admin.phone!),
              if (admin.farmersCount != null)
                (Icons.groups_outlined, saT('farmers'), '${admin.farmersCount}'),
              if (admin.cowsCount != null)
                (Icons.pets_outlined, saT('cows'), '${admin.cowsCount}'),
            ]),
            SizedBox(height: 16),
            if (_busy)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (admin.isPending)
                FilledButton.icon(
                  onPressed: _resend,
                  icon: Icon(Icons.forward_to_inbox_rounded, size: 20),
                  label: Text(saT('resend')),
                )
              else ...[
                FilledButton.icon(
                  onPressed: _renew,
                  icon: Icon(Icons.autorenew_rounded, size: 20),
                  label: Text(saT('renew')),
                ),
                SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _resetPassword,
                  icon: Icon(Icons.lock_reset_rounded, size: 20),
                  label: Text(saT('reset_pwd')),
                ),
              ],
              SizedBox(height: 6),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: p.danger),
                onPressed: _delete,
                icon: Icon(Icons.delete_outline_rounded),
                label: Text(saT('delete')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Saisie d'un nouveau mot de passe temporaire (renvoi d'invitation).
class _PasswordPromptDialog extends StatefulWidget {
  _PasswordPromptDialog({required this.initial});

  final String initial;

  @override
  State<_PasswordPromptDialog> createState() => _PasswordPromptDialogState();
}

class _PasswordPromptDialogState extends State<_PasswordPromptDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: SaLang.instance.direction,
        child: AlertDialog(
          title: Text(saT('resend_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                saT('resend_hint'),
                style: TextStyle(fontSize: 13, color: context.pal.textGrey),
              ),
              SizedBox(height: 12),
              TextField(
                controller: _controller,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: saT('f_password'),
                  errorText: _error,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(saT('cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: Size(100, 44)),
              onPressed: () {
                final value = _controller.text;
                if (value.length < 8) {
                  setState(() => _error = saT('v_password'));
                  return;
                }
                Navigator.pop(context, value);
              },
              child: Text(saT('send')),
            ),
          ],
        ),
      );
}
