import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../models/alert.dart';
import '../../services/alert_service.dart';
import '../../services/api_client.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/widgets.dart';
import '../../widgets/loading.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen>
    with WidgetsBindingObserver {
  Timer? _pollTimer;
  List<Alert>? _alerts;
  String? _statusFilter;
  String? _errorMessage;
  bool _isLoading = true;
  bool _isFetching = false;
  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAlerts(showLoading: true, force: true);
    _startPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadAlerts(force: true);
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  @override
  void dispose() {
    _stopPolling();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      final lifecycleState = WidgetsBinding.instance.lifecycleState;
      if (lifecycleState == null ||
          lifecycleState == AppLifecycleState.resumed) {
        _loadAlerts();
      } else {
        _stopPolling();
      }
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _loadAlerts({
    bool showLoading = false,
    bool force = false,
  }) async {
    if (_isFetching && !force) return;
    _isFetching = true;
    final requestVersion = ++_requestVersion;
    if (showLoading && mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final alerts = await AlertService.instance.listAlerts(
        status: _statusFilter,
      );
      if (mounted && requestVersion == _requestVersion) {
        setState(() {
          _alerts = alerts;
          _errorMessage = null;
        });
      }
    } on ApiException catch (error) {
      if (mounted && requestVersion == _requestVersion) {
        setState(() => _errorMessage = error.message);
      }
    } on FormatException {
      if (mounted && requestVersion == _requestVersion) {
        setState(() => _errorMessage = AppStrings.alertLoadError);
      }
    } finally {
      if (mounted && requestVersion == _requestVersion) {
        setState(() {
          _isLoading = false;
          _isFetching = false;
        });
      }
    }
  }

  void _selectFilter(String? status) {
    if (_statusFilter == status) return;
    setState(() => _statusFilter = status);
    _loadAlerts(showLoading: true, force: true);
  }

  String _severityLabel(AlertSeverity severity) => switch (severity) {
        AlertSeverity.info => AppStrings.alertSeverityInfo,
        AlertSeverity.warning => AppStrings.alertSeverityWarning,
        AlertSeverity.critical => AppStrings.alertSeverityCritical,
      };

  String _actionLabel(String action) => switch (action) {
        'sell' => AppStrings.alertActionSell,
        'vet' => AppStrings.alertActionVet,
        'butcher' => AppStrings.alertActionButcher,
        _ => action,
      };

  String _appetiteLabel(String appetiteClass) => switch (appetiteClass) {
        'low' => AppStrings.alertAppetiteLow,
        'normal' => AppStrings.alertAppetiteNormal,
        'high' => AppStrings.alertAppetiteHigh,
        _ => appetiteClass,
      };

  String _formatDate(DateTime dateTime) {
    final date = dateTime.toLocal();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year} $hour:$minute';
  }

  String _formatPercentage(double value) =>
      value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openAlert(Alert alert) async {
    final action = await showAppDialog<String>(
      context,
      builder: (context) => _AlertDetailsDialog(
        alert: alert,
        severityLabel: _severityLabel(alert.severity),
        actionLabel: alert.action == null ? null : _actionLabel(alert.action!),
        appetiteLabel: alert.appetiteClass == null
            ? null
            : _appetiteLabel(alert.appetiteClass!),
        appetiteText: alert.appetitePct?.isNotEmpty ?? false
            ? alert.appetitePct!.entries
                .map((e) => '${e.key}: ${_formatPercentage(e.value)}%')
                .join(' · ')
            : null,
        created: _formatDate(alert.createdAt),
        readAt: alert.readAt == null ? null : _formatDate(alert.readAt!),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'read') {
      await _markRead(alert);
    } else if (action == 'delete') {
      await _delete(alert);
    }
  }

  Future<void> _markRead(Alert alert) async {
    try {
      await AlertService.instance.markRead(alert.id);
      _toast('Alert marked as read.');
      await _loadAlerts(force: true);
    } on ApiException catch (error) {
      _toast(error.isNetworkError ? AppStrings.networkError : error.message);
    }
  }

  Future<void> _delete(Alert alert) async {
    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.delete,
      title: 'Delete this alert?',
      message:
          'This alert will be permanently deleted. This action cannot be undone.',
      detail: _severityLabel(alert.severity),
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    try {
      await AlertService.instance.deleteAlert(alert.id);
      _toast('Alert deleted.');
      await _loadAlerts(force: true);
    } on ApiException catch (error) {
      _toast(error.isNetworkError ? AppStrings.networkError : error.message);
    }
  }

  Widget _filterChip(String? status, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _statusFilter == status,
          showCheckmark: false,
          selectedColor: context.pal.primary,
          backgroundColor: context.pal.surface,
          side: BorderSide(
            color: _statusFilter == status
                ? context.pal.primary
                : context.pal.line,
          ),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            color: _statusFilter == status
                ? context.onPrimary
                : context.pal.textDark,
          ),
          onSelected: (_) => _selectFilter(status),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text(AppStrings.alertsTitle)),
        body: RefreshIndicator(
          onRefresh: () => _loadAlerts(force: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip(null, AppStrings.alertFilterAll),
                    _filterChip('unread', AppStrings.alertFilterUnread),
                    _filterChip('read', AppStrings.alertFilterRead),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_errorMessage != null) ...[
                Text(
                  _errorMessage!,
                  style: TextStyle(color: context.pal.warn),
                ),
                if (_alerts == null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () =>
                          _loadAlerts(showLoading: true, force: true),
                      child: const Text(AppStrings.retry),
                    ),
                  ),
              ],
              if (_isLoading && _alerts == null)
                const SkeletonList(count: 5)
              else if (_alerts?.isEmpty ?? false)
                Padding(
                  padding: const EdgeInsets.all(36),
                  child: Center(
                    child: Text(
                      AppStrings.alertEmpty,
                      style: TextStyle(color: context.pal.textGrey),
                    ),
                  ),
                )
              else
                for (var i = 0; i < (_alerts ?? []).length; i++) ...[
                  _AlertCard(
                    alert: _alerts![i],
                    delayMs: (i < 8 ? i : 8) * 45,
                    severityLabel: _severityLabel(_alerts![i].severity),
                    created: _formatDate(_alerts![i].createdAt),
                    onTap: () => _openAlert(_alerts![i]),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      );
}

IconData _severityIcon(AlertSeverity severity) => switch (severity) {
      AlertSeverity.info => Icons.info_outline_rounded,
      AlertSeverity.warning => Icons.warning_amber_rounded,
      AlertSeverity.critical => Icons.error_outline_rounded,
    };

/// Carte compacte : titre = sévérité, aperçu du message ; un tap ouvre le détail.
class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.alert,
    required this.severityLabel,
    required this.created,
    required this.onTap,
    this.delayMs = 0,
  });

  final Alert alert;
  final String severityLabel;
  final String created;
  final VoidCallback onTap;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = alert.severity.color;
    return AppCard(
      delayMs: delayMs,
      onTap: onTap,
      color: alert.isRead ? p.surface : color.withAlpha(20),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withAlpha(30),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(_severityIcon(alert.severity), color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        severityLabel,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                    if (!alert.isRead)
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: kNotifRed,
                          shape: BoxShape.circle,
                        ),
                      )
                    else
                      Icon(Icons.done_all_rounded,
                          size: 17, color: p.textGrey),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  alert.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: alert.isRead ? p.textGrey : p.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (alert.cowId != null) ...[
                      Icon(Icons.pets_outlined, size: 13, color: p.textGrey),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          alert.cowId!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: p.textGrey),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      created,
                      style: TextStyle(fontSize: 11.5, color: p.textGrey),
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

/// Popup avec le message complet et le bouton « Mark as read » / « Delete ».
class _AlertDetailsDialog extends StatelessWidget {
  const _AlertDetailsDialog({
    required this.alert,
    required this.severityLabel,
    required this.actionLabel,
    required this.appetiteLabel,
    required this.appetiteText,
    required this.created,
    required this.readAt,
  });

  final Alert alert;
  final String severityLabel;
  final String? actionLabel;
  final String? appetiteLabel;
  final String? appetiteText;
  final String created;
  final String? readAt;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = alert.severity.color;
    final screenHeight = MediaQuery.of(context).size.height;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: 380,
            maxHeight: screenHeight * 0.82,
          ),
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(AppRadius.dialog),
            border: Border.all(color: color.withAlpha(70)),
            boxShadow: [
              BoxShadow(
                color: color.withAlpha(36),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: color.withAlpha(30),
                      borderRadius: BorderRadius.circular(AppRadius.button),
                    ),
                    child: Icon(_severityIcon(alert.severity), color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      severityLabel,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                  Pill(
                    alert.isRead
                        ? AppStrings.alertStatusRead
                        : AppStrings.alertStatusUnread,
                    alert.isRead ? p.textGrey : kNotifRed,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: p.bg,
                          borderRadius: BorderRadius.circular(AppRadius.button),
                        ),
                        child: Text(
                          alert.message,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: p.textDark,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (alert.cowId != null)
                        _row(context, Icons.pets_outlined,
                            AppStrings.alertCowLabel, alert.cowId!),
                      _row(context, Icons.category_outlined,
                          AppStrings.alertTypeLabel, alert.type),
                      if (actionLabel != null)
                        _row(context, Icons.bolt_outlined,
                            AppStrings.alertActionLabel, actionLabel!),
                      if (appetiteLabel != null)
                        _row(context, Icons.restaurant_outlined,
                            AppStrings.alertAppetiteClassLabel, appetiteLabel!),
                      if (appetiteText != null)
                        _row(context, Icons.percent_rounded,
                            AppStrings.alertAppetitePercentagesLabel,
                            appetiteText!),
                      _row(context, Icons.schedule_rounded,
                          AppStrings.alertCreatedAtLabel, created),
                      if (readAt != null)
                        _row(context, Icons.done_all_rounded,
                            AppStrings.alertReadAtLabel, readAt!),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: alert.isRead
                        ? FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.danger,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => Navigator.pop(context, 'delete'),
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 19),
                            label: const Text('Delete'),
                          )
                        : FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => Navigator.pop(context, 'read'),
                            icon: const Icon(Icons.done_all_rounded, size: 19),
                            label: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Mark as read', maxLines: 1),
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

  Widget _row(BuildContext context, IconData icon, String label, String value) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: p.textGrey),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: Text(label, style: TextStyle(fontSize: 12.5, color: p.textGrey)),
          ),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
