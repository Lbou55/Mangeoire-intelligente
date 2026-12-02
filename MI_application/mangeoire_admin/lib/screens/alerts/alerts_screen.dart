import '../../core/sa_strings.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../models/alert.dart';
import '../../services/alert_service.dart';
import '../../services/api_client.dart';
import '../cows/cow_detail_screen.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/widgets.dart';
import '../../widgets/loading.dart';
import 'package:flutter/services.dart';
import '../../native/admin_native.dart';

class AlertsScreen extends StatefulWidget {
  AlertsScreen({super.key});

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
  Set<String>? _previousAlertIds;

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

  Future<void> _testNativeNotification() async {
    try {
      final shown = await AdminNative.testNotification();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(shown
            ? 'Notification de test envoyée. Vérifie le panneau des notifications.'
            : 'Notifications désactivées. Vérifie leur autorisation dans Android.'),
      ));
    } on PlatformException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’envoyer la notification de test.')),
      );
    } on MissingPluginException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Le test natif est disponible sur Android.')),
      );
    }
  }

  Future<void> _checkNativeAlerts() async {
    try {
      await AdminNative.checkNotificationsNow();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vérification native lancée. Les nouvelles alertes peuvent arriver dans un instant.')),
      );
    } on PlatformException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de lancer la vérification native.')),
      );
    } on MissingPluginException {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La vérification native est disponible sur Android.')),
      );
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
    _pollTimer = Timer.periodic(Duration(seconds: 20), (_) {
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
      final alerts = await AlertService.instance.listAlerts();
      if (mounted && requestVersion == _requestVersion) {
        final previousIds = _previousAlertIds;
        final isResumed =
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
        final newTaskAlerts = previousIds == null || !isResumed
            ? <Alert>[]
            : alerts
                .where((alert) =>
                    alert.isTaskDone &&
                    !alert.isRead &&
                    !previousIds.contains(alert.id))
                .toList(growable: false);
        if (isResumed) {
          _previousAlertIds = {for (final alert in alerts) alert.id};
        }
        setState(() {
          _alerts = alerts;
          _errorMessage = null;
        });
        for (final alert in newTaskAlerts) {
          _showTaskDoneSnackBar(alert);
        }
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
    if (_statusFilter == status && !_completedTasksOnly) return;
    setState(() {
      _statusFilter = status;
      _completedTasksOnly = false;
    });
  }

  bool _completedTasksOnly = false;

  List<Alert> get _visibleAlerts => (_alerts ?? [])
      .where((alert) =>
          (_statusFilter == null || alert.status == _statusFilter) &&
          (!_completedTasksOnly || alert.isTaskDone))
      .toList(growable: false);

  void _selectCompletedTasks() {
    setState(() {
      _statusFilter = null;
      _completedTasksOnly = true;
    });
  }

  void _showTaskDoneSnackBar(Alert alert) {
    if (!mounted) return;
    unawaited(HapticFeedback.lightImpact());
    final task =
        alert.action == null ? alert.message : _actionLabel(alert.action!);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            tr('{name} finished: {task}', {
              'name': alert.doneBy ?? '',
              'task': task,
            }),
          ),
          action: SnackBarAction(
            label: tr('View'),
            onPressed: () => _openAlert(alert),
          ),
        ),
      );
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
        'weigh' => AppStrings.alertActionWeigh,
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
    if (alert.isTaskDone) {
      if (!alert.isRead) {
        try {
          await AlertService.instance.markRead(alert.id);
          await _loadAlerts(force: true);
        } on ApiException catch (error) {
          _toast(
              error.isNetworkError ? AppStrings.networkError : error.message);
          return;
        }
      }
      final cowId = alert.cowId;
      if (cowId != null && mounted) {
        _stopPolling();
        await Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => CowDetailScreen(cowId: cowId)),
        );
        if (mounted) _startPolling();
      }
      return;
    }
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
      _toast(tr('Alert marked as read.'));
      await _loadAlerts(force: true);
    } on ApiException catch (error) {
      _toast(error.isNetworkError ? AppStrings.networkError : error.message);
    }
  }

  Future<void> _delete(Alert alert) async {
    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.delete,
      title: tr('Delete this alert?'),
      message: tr(
          'This alert will be permanently deleted. This action cannot be undone.'),
      detail: _severityLabel(alert.severity),
      confirmLabel: tr('Delete'),
    );
    if (!ok || !mounted) return;
    try {
      await AlertService.instance.deleteAlert(alert.id);
      _toast(tr('Alert deleted.'));
      await _loadAlerts(force: true);
    } on ApiException catch (error) {
      _toast(error.isNetworkError ? AppStrings.networkError : error.message);
    }
  }

  Widget _filterChip(String? status, String label) => Padding(
        padding: EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: !_completedTasksOnly && _statusFilter == status,
          showCheckmark: false,
          selectedColor: context.pal.primary,
          backgroundColor: context.pal.surface,
          side: BorderSide(
            color: !_completedTasksOnly && _statusFilter == status
                ? context.pal.primary
                : context.pal.line,
          ),
          labelStyle: TextStyle(
            fontWeight: FontWeight.w600,
            color: !_completedTasksOnly && _statusFilter == status
                ? context.onPrimary
                : context.pal.textDark,
          ),
          onSelected: (_) => _selectFilter(status),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final alerts = _visibleAlerts;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.alertsTitle),
        actions: [
          IconButton(
            tooltip: 'Vérifier les nouvelles alertes maintenant',
            icon: const Icon(Icons.sync_rounded),
            onPressed: _checkNativeAlerts,
          ),
          IconButton(
            tooltip: 'Tester la notification Android',
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: _testNativeNotification,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadAlerts(force: true),
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip(null, AppStrings.alertFilterAll),
                  _filterChip('unread', AppStrings.alertFilterUnread),
                  _filterChip('read', AppStrings.alertFilterRead),
                  Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(tr('Completed tasks')),
                      selected: _completedTasksOnly,
                      showCheckmark: false,
                      selectedColor: context.pal.primary,
                      backgroundColor: context.pal.surface,
                      side: BorderSide(
                        color: _completedTasksOnly
                            ? context.pal.primary
                            : context.pal.line,
                      ),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _completedTasksOnly
                            ? context.onPrimary
                            : context.pal.textDark,
                      ),
                      onSelected: (_) => _selectCompletedTasks(),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12),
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
                    child: Text(AppStrings.retry),
                  ),
                ),
            ],
            if (_isLoading && _alerts == null)
              SkeletonList(count: 5)
            else if (_alerts != null && alerts.isEmpty)
              Padding(
                padding: EdgeInsets.all(36),
                child: Center(
                  child: Text(
                    AppStrings.alertEmpty,
                    style: TextStyle(color: context.pal.textGrey),
                  ),
                ),
              )
            else
              for (var i = 0; i < alerts.length; i++) ...[
                _AlertCard(
                  alert: alerts[i],
                  delayMs: (i < 8 ? i : 8) * 45,
                  severityLabel: _severityLabel(alerts[i].severity),
                  created: _formatDate(alerts[i].createdAt),
                  actionLabel: alerts[i].action == null
                      ? null
                      : _actionLabel(alerts[i].action!),
                  onTap: () => _openAlert(alerts[i]),
                ),
                SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

IconData _severityIcon(AlertSeverity severity) => switch (severity) {
      AlertSeverity.info => Icons.info_outline_rounded,
      AlertSeverity.warning => Icons.warning_amber_rounded,
      AlertSeverity.critical => Icons.error_outline_rounded,
    };

IconData _taskActionIcon(String? action) => switch (action) {
      'sell' => Icons.sell_outlined,
      'vet' => Icons.medical_services_outlined,
      'butcher' => Icons.content_cut_rounded,
      'weigh' => Icons.monitor_weight_outlined,
      _ => Icons.task_alt_rounded,
    };

/// Carte compacte : titre = sévérité, aperçu du message ; un tap ouvre le détail.
class _AlertCard extends StatelessWidget {
  _AlertCard({
    required this.alert,
    required this.severityLabel,
    required this.created,
    required this.actionLabel,
    required this.onTap,
    this.delayMs = 0,
  });

  final Alert alert;
  final String severityLabel;
  final String created;
  final String? actionLabel;
  final VoidCallback onTap;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    if (alert.isTaskDone) {
      final color = Color(0xFF2E9E5B);
      return AppCard(
        delayMs: delayMs,
        onTap: onTap,
        color: alert.isRead ? p.surface : Color(0xFFEAF6ED),
        padding: EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Color(0xFFE0F1E5),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_rounded, color: color),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Done by {name}', {'name': alert.doneBy ?? ''}),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (alert.cowId != null)
                        Pill(alert.cowId!, p.textGrey,
                            icon: Icons.pets_outlined),
                      if (actionLabel != null)
                        Pill(
                          actionLabel!,
                          color,
                          icon: _taskActionIcon(alert.action),
                        ),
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
    final color = alert.severity.color;
    return AppCard(
      delayMs: delayMs,
      onTap: onTap,
      color: alert.isRead ? p.surface : color.withAlpha(20),
      padding: EdgeInsets.all(14),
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
          SizedBox(width: 12),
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
                        decoration: BoxDecoration(
                          color: kNotifRed,
                          shape: BoxShape.circle,
                        ),
                      )
                    else
                      Icon(Icons.done_all_rounded, size: 17, color: p.textGrey),
                  ],
                ),
                SizedBox(height: 4),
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
                SizedBox(height: 8),
                Row(
                  children: [
                    if (alert.cowId != null) ...[
                      Icon(Icons.pets_outlined, size: 13, color: p.textGrey),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          alert.cowId!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: p.textGrey),
                        ),
                      ),
                      SizedBox(width: 10),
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
  _AlertDetailsDialog({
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
          margin: EdgeInsets.symmetric(horizontal: 24),
          padding: EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(AppRadius.dialog),
            border: Border.all(color: color.withAlpha(70)),
            boxShadow: [
              BoxShadow(
                color: color.withAlpha(36),
                blurRadius: 30,
                offset: Offset(0, 12),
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
                  SizedBox(width: 12),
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
              SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(14),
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
                      SizedBox(height: 10),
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
                        _row(
                            context,
                            Icons.percent_rounded,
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
              SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: Text(tr('Close')),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: alert.isRead
                        ? FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.danger,
                              foregroundColor: Colors.white,
                              minimumSize: Size.fromHeight(48),
                            ),
                            onPressed: () => Navigator.pop(context, 'delete'),
                            icon: Icon(Icons.delete_outline_rounded, size: 19),
                            label: Text(tr('Delete')),
                          )
                        : FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: Size.fromHeight(48),
                            ),
                            onPressed: () => Navigator.pop(context, 'read'),
                            icon: Icon(Icons.done_all_rounded, size: 19),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(tr('Mark as read'), maxLines: 1),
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
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: p.textGrey),
          SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: Text(label,
                style: TextStyle(fontSize: 12.5, color: p.textGrey)),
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
