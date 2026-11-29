import 'package:flutter/material.dart';

import '../../core/sa_strings.dart';
import '../../core/theme.dart';
import '../../services/api_client.dart';
import '../../services/superadmin_service.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/loading.dart';
import '../../widgets/widgets.dart';
import 'sa_common.dart';

/// Demandes des admins : renouvellements d'abonnement (et inscriptions
/// envoyées depuis « Request access »).
class SaRenewalsScreen extends StatefulWidget {
  const SaRenewalsScreen({super.key});

  @override
  State<SaRenewalsScreen> createState() => _SaRenewalsScreenState();
}

class _SaRenewalsScreenState extends State<SaRenewalsScreen> {
  static const _filters = [
    ('pending', 'req_pending'),
    ('approved', 'req_approved'),
    ('rejected', 'req_rejected'),
  ];

  List<SaRequest>? _requests;
  String _status = 'pending';
  String? _error;
  bool _loading = true;
  String? _busyId;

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
      final requests = await SuperadminService.instance.listRequests(_status);
      if (mounted) setState(() => _requests = requests);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = saErrorText(error));
    } on FormatException {
      if (mounted) setState(() => _error = saT('unknown_error'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setStatus(String status) {
    if (status == _status) return;
    setState(() {
      _status = status;
      _requests = null;
    });
    _load();
  }

  Future<void> _approve(SaRequest request) async {
    final months = await saPickMonths(context, title: saT('approve_for'));
    if (months == null || !mounted) return;
    setState(() => _busyId = request.id);
    try {
      final result =
          await SuperadminService.instance.approveRequest(request.id, months);
      if (!mounted) return;
      final password = result['temp_password'];
      if (request.isSignup && password is String) {
        await saShowSecretDialog(
          context,
          title: saT('account_created'),
          message: saT('account_created_msg', {'e': request.email}),
          secret: password,
          hint: saT('temp_pwd_hint'),
        );
      } else {
        saSnack(context, saT('approved_ok'));
      }
      if (mounted) await _load();
    } on ApiException catch (error) {
      if (mounted) {
        saSnack(
          context,
          error.statusCode == 409 ? saT('not_pending') : saErrorText(error),
        );
        if (error.statusCode == 409) await _load();
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _reject(SaRequest request) async {
    final ok = await saConfirm(
      context,
      kind: ConfirmKind.delete,
      title: saT('reject_title'),
      message: saT('reject_msg'),
      confirmLabel: saT('reject'),
      detail: request.name,
    );
    if (!ok || !mounted) return;
    setState(() => _busyId = request.id);
    try {
      await SuperadminService.instance.rejectRequest(request.id);
      if (!mounted) return;
      saSnack(context, saT('rejected_ok'));
      await _load();
    } on ApiException catch (error) {
      if (mounted) {
        saSnack(
          context,
          error.statusCode == 409 ? saT('not_pending') : saErrorText(error),
        );
        if (error.statusCode == 409) await _load();
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) => SaLocalized(builder: _buildBody);

  Widget _buildBody(BuildContext context) {
    final requests = _requests;
    return Scaffold(
      appBar: saAppBar(context, saT('renewals_title')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final (status, key) in _filters)
                  ChoiceChip(
                    label: Text(saT(key)),
                    selected: _status == status,
                    onSelected: (_) => _setStatus(status),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading && requests == null)
              const SkeletonList(count: 4, itemHeight: 130)
            else if (_error != null && requests == null)
              SaEmptyState(
                icon: Icons.cloud_off_rounded,
                message: _error!,
                isError: true,
                onRetry: _load,
              )
            else if (requests == null || requests.isEmpty)
              SaEmptyState(
                icon: Icons.calendar_month_rounded,
                message: saT('no_requests'),
              )
            else
              for (var i = 0; i < requests.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _RequestCard(
                    request: requests[i],
                    delayMs: (i < 8 ? i : 8) * 45,
                    busy: _busyId == requests[i].id,
                    onApprove: () => _approve(requests[i]),
                    onReject: () => _reject(requests[i]),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.busy,
    required this.onApprove,
    required this.onReject,
    this.delayMs = 0,
  });

  final SaRequest request;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final statusColor = switch (request.status) {
      'approved' => p.accent,
      'rejected' => p.danger,
      _ => p.warn,
    };
    final statusKey = switch (request.status) {
      'approved' => 'st_approved',
      'rejected' => 'st_rejected',
      _ => 'st_pending',
    };
    return AppCard(
      delayMs: delayMs,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonAvatar(request.name, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.textDark,
                      ),
                    ),
                    Text(
                      request.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontSize: 12.5, color: p.textGrey),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Pill(
                request.isSignup ? saT('req_signup') : saT('req_renewal'),
                request.isSignup ? p.secondary : p.primary,
                icon: request.isSignup
                    ? Icons.person_add_alt_1_rounded
                    : Icons.autorenew_rounded,
              ),
              Pill(saT(statusKey), statusColor),
              if (request.createdAt != null)
                Pill(saFormatDate(request.createdAt), p.textGrey,
                    icon: Icons.event_rounded),
            ],
          ),
          if (request.phone != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.phone_outlined, size: 15, color: p.textGrey),
                const SizedBox(width: 6),
                Text(
                  request.phone!,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 13, color: p.textGrey),
                ),
              ],
            ),
          ],
          if (request.message != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.chip),
              ),
              child: Text(
                request.message!,
                style: TextStyle(fontSize: 13, height: 1.4, color: p.textDark),
              ),
            ),
          ],
          if (request.isPending) ...[
            const SizedBox(height: 14),
            if (busy)
              const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.danger,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: onReject,
                      child: Text(saT('reject')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: onApprove,
                      child: Text(saT('approve')),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
