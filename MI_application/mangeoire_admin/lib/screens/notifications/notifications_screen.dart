import '../../core/sa_strings.dart';
import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../models/alert.dart';
import '../../models/models.dart';
import '../../services/alert_service.dart';
import '../../services/api_client.dart';
import '../../services/cow_service.dart';
import '../../widgets/action_animation.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/loading.dart';
import '../../widgets/widgets.dart';

final _actionColors = <String, Color>{
  'sell': Color(0xFF2E9E5B),
  'vet': Color(0xFF4A90C2),
  'butcher': Color(0xFF8B5E3C),
  'weigh': Color(0xFFD97706),
  'none': Color(0xFF6B7F73),
};

Map<String, String> get _actionLabels => {
      'sell': tr('Sell'),
      'vet': tr('Vet'),
      'butcher': tr('Butcher'),
      'weigh': tr('Weigh'),
      'none': tr('Message only'),
    };

final _actionIcons = <String, IconData>{
  'sell': Icons.sell_outlined,
  'vet': Icons.medical_services_outlined,
  'butcher': Icons.content_cut_rounded,
  'weigh': Icons.monitor_weight_outlined,
  'none': Icons.chat_bubble_outline_rounded,
};

String _template(String action, String? cowId) {
  final cow = cowId ?? tr('the cow');
  return switch (action) {
    'sell' => tr('Please prepare {cow} for sale.', {'cow': cow}),
    'vet' => tr('Please call the vet for {cow}.', {'cow': cow}),
    'butcher' => tr('Please send {cow} to the butcher.', {'cow': cow}),
    'weigh' => tr('Please weigh {cow}.', {'cow': cow}),
    _ => '',
  };
}

String _ago(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return tr('just now');
  if (diff.inMinutes < 60) return tr('{n} min ago', {'n': '${diff.inMinutes}'});
  if (diff.inHours < 24) return tr('{n} h ago', {'n': '${diff.inHours}'});
  if (diff.inDays < 7) return tr('{n} d ago', {'n': '${diff.inDays}'});
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

/// Envoyer une notification aux éleveurs : choix de l'action, de la vache et
/// du texte, puis historique des notifications envoyées.
class NotificationsScreen extends StatefulWidget {
  NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _messageController = TextEditingController();

  List<Cow>? _cows;
  String? _cowsError;
  String? _cowId;
  String _action = 'sell';
  String _severity = 'info';
  bool _messageEdited = false;
  bool _sending = false;
  String? _formError;

  List<Alert>? _sent;
  String? _sentError;
  bool _sentLoading = true;

  @override
  void initState() {
    super.initState();
    _applyTemplate();
    _loadCows();
    _loadSent();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _applyTemplate() {
    if (_messageEdited) return;
    _messageController.text = _template(_action, _cowId);
  }

  Future<void> _loadCows() async {
    setState(() => _cowsError = null);
    try {
      final cows = await CowService.instance.listProfiles();
      if (mounted) setState(() => _cows = cows);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _cowsError =
              error.isNetworkError ? AppStrings.networkError : error.message;
        });
      }
    } on FormatException {
      if (mounted) setState(() => _cowsError = AppStrings.invalidResponse);
    }
  }

  Future<void> _loadSent() async {
    setState(() {
      _sentLoading = true;
      _sentError = null;
    });
    try {
      final alerts = await AlertService.instance.listAlerts(limit: 50);
      if (mounted) {
        setState(
            () => _sent = alerts.where((alert) => !alert.isTaskDone).toList());
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _sentError =
              error.isNetworkError ? AppStrings.networkError : error.message;
        });
      }
    } on FormatException {
      if (mounted) setState(() => _sentError = AppStrings.invalidResponse);
    } finally {
      if (mounted) setState(() => _sentLoading = false);
    }
  }

  Future<void> _refresh() async {
    await Future.wait([_loadCows(), _loadSent()]);
  }

  Future<void> _pickCow() async {
    final cows = _cows;
    if (cows == null) {
      if (_cowsError != null) await _loadCows();
      return;
    }
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.pal.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CowPickerSheet(cows: cows, selected: _cowId),
    );
    if (picked != null && mounted) {
      setState(() {
        _cowId = picked;
        _formError = null;
      });
      _applyTemplate();
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    final message = _messageController.text.trim();
    final hasAction = _action != 'none';
    if (hasAction && _cowId == null) {
      setState(() => _formError = tr('Choose a cow first.'));
      return;
    }
    if (message.isEmpty) {
      setState(() => _formError = AppStrings.alertMessageRequired);
      return;
    }
    setState(() => _formError = null);

    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.send,
      title: tr('Send this notification?'),
      message: hasAction
          ? '${tr('{c} · cow {id}', {
                  'c': '${_actionLabels[_action]}',
                  'id': '$_cowId'
                })}. ${tr('It will be sent to all farmers.')}'
          : tr('This message will be sent to all farmers.'),
      confirmLabel: tr('Send'),
    );
    if (!ok || !mounted) return;

    setState(() => _sending = true);
    try {
      await AlertService.instance.createAlert(
        message: message,
        severity: _severity,
        cowId: _cowId,
        action: hasAction ? _action : null,
      );
      if (!mounted) return;
      if (hasAction) await showActionAnimation(context, _action);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(tr('Notification sent.'))));
      setState(() => _messageEdited = false);
      _applyTemplate();
      await _loadSent();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _formError =
              error.isNetworkError ? AppStrings.networkError : error.message;
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(Alert alert) async {
    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.delete,
      title: tr('Delete this notification?'),
      message: tr('It will be removed from the history.'),
      confirmLabel: tr('Delete'),
    );
    if (!ok || !mounted) return;
    try {
      await AlertService.instance.deleteAlert(alert.id);
      await _loadSent();
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(
              error.isNetworkError ? AppStrings.networkError : error.message,
            ),
          ));
      }
    }
  }

  Widget _actionTile(String action) {
    final p = context.pal;
    final color = _actionColors[action]!;
    final selected = _action == action;
    return Expanded(
      child: AppCard(
        padding: EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        color: selected ? color.withAlpha(28) : p.surface,
        onTap: _sending
            ? null
            : () {
                setState(() {
                  _action = action;
                  _formError = null;
                });
                _applyTemplate();
              },
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withAlpha(selected ? 60 : 30),
                borderRadius: BorderRadius.circular(14),
                border: selected ? Border.all(color: color, width: 1.5) : null,
              ),
              child: Icon(_actionIcons[action], color: color),
            ),
            SizedBox(height: 8),
            Text(
              _actionLabels[action]!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: p.textDark,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _severityChip(String value, String label) {
    final p = context.pal;
    final selected = _severity == value;
    return Padding(
      padding: EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: p.primary,
        backgroundColor: p.surface,
        side: BorderSide(color: selected ? p.primary : p.line),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: selected ? context.onPrimary : p.textDark,
        ),
        onSelected: _sending ? null : (_) => setState(() => _severity = value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final needsCow = _action != 'none';
    return Scaffold(
      appBar: AppBar(title: Text(tr('Notifications'))),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 4, 20, 110),
          children: [
            SectionTitle(tr('New notification')),
            Row(
              children: [
                _actionTile('sell'),
                SizedBox(width: 10),
                _actionTile('vet'),
              ],
            ),
            SizedBox(height: 10),
            Row(
              children: [
                _actionTile('butcher'),
                SizedBox(width: 10),
                _actionTile('weigh'),
              ],
            ),
            SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _sending
                    ? null
                    : () {
                        setState(() {
                          _action = 'none';
                          _formError = null;
                        });
                        _applyTemplate();
                      },
                icon: Icon(
                  _action == 'none'
                      ? Icons.check_circle_rounded
                      : Icons.chat_bubble_outline_rounded,
                  size: 18,
                ),
                label: Text(tr('Message only, no action')),
              ),
            ),
            SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.button),
              onTap: _sending ? null : _pickCow,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: needsCow ? tr('Cow') : tr('Cow (optional)'),
                  prefixIcon: Icon(Icons.pets_outlined),
                  suffixIcon: Icon(Icons.expand_more_rounded),
                ),
                child: Text(
                  _cowId ??
                      (_cowsError != null
                          ? tr('Tap to retry loading cows')
                          : _cows == null
                              ? tr('Loading cows…')
                              : tr('Choose a cow')),
                  style: TextStyle(
                    color: _cowId == null ? p.textGrey : p.textDark,
                    fontWeight:
                        _cowId == null ? FontWeight.w400 : FontWeight.w700,
                  ),
                ),
              ),
            ),
            SizedBox(height: 14),
            TextField(
              controller: _messageController,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              readOnly: _sending,
              onChanged: (_) => _messageEdited = true,
              decoration: InputDecoration(
                labelText: AppStrings.alertMessageLabel,
                alignLabelWithHint: true,
              ),
            ),
            SizedBox(height: 6),
            Row(
              children: [
                _severityChip('info', tr('Info')),
                _severityChip('warning', tr('Warning')),
                _severityChip('critical', tr('Critical')),
              ],
            ),
            if (_formError != null) ...[
              SizedBox(height: 12),
              Text(_formError!, style: TextStyle(color: p.warn)),
            ],
            SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: Size.fromHeight(52),
              ),
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(Icons.send_rounded, size: 20),
              label:
                  Text(_sending ? AppStrings.sending : tr('Send notification')),
            ),
            SectionTitle(tr('Sent notifications')),
            ..._sentList(),
          ],
        ),
      ),
    );
  }

  List<Widget> _sentList() {
    final p = context.pal;
    final sent = _sent;
    if (_sentLoading && sent == null) {
      return [SkeletonList(count: 3, itemHeight: 84)];
    }
    if (sent == null) {
      return [
        AppCard(
          child: Column(
            children: [
              Text(_sentError ?? AppStrings.invalidResponse,
                  style: TextStyle(color: p.warn)),
              SizedBox(height: 8),
              OutlinedButton(onPressed: _loadSent, child: Text(tr('Retry'))),
            ],
          ),
        ),
      ];
    }
    if (sent.isEmpty) {
      return [
        AppCard(
          child: Center(
            child: Text(
              tr('Nothing sent yet.'),
              style: TextStyle(color: p.textGrey),
            ),
          ),
        ),
      ];
    }
    return [
      for (var i = 0; i < sent.length; i++) ...[
        _SentCard(
          alert: sent[i],
          delayMs: (i < 8 ? i : 8) * 40,
          onDelete: () => _delete(sent[i]),
        ),
        SizedBox(height: 10),
      ],
    ];
  }
}

class _SentCard extends StatelessWidget {
  _SentCard({
    required this.alert,
    required this.delayMs,
    required this.onDelete,
  });

  final Alert alert;
  final int delayMs;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final key = alert.action ?? 'none';
    final color = _actionColors[key] ?? p.primary;
    return AppCard(
      delayMs: delayMs,
      padding: EdgeInsets.fromLTRB(14, 12, 6, 12),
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
            child: Icon(_actionIcons[key] ?? Icons.notifications_none,
                color: color),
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
                        _actionLabels[key] ?? key,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: p.textDark,
                        ),
                      ),
                    ),
                    alert.action == null
                        ? Pill(
                            alert.isRead ? tr('Read') : tr('Sent'),
                            alert.isRead ? p.primary : p.warn,
                          )
                        : Pill(
                            alert.done
                                ? tr('Done by {name}', {
                                    'name': alert.doneBy ?? '',
                                  })
                                : tr('Waiting for the farmer'),
                            alert.done ? Color(0xFF2E9E5B) : p.textGrey,
                            icon: alert.done ? Icons.check_rounded : null,
                          ),
                  ],
                ),
                SizedBox(height: 4),
                Text(
                  alert.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      TextStyle(fontSize: 12.5, height: 1.4, color: p.textGrey),
                ),
                SizedBox(height: 6),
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
                      _ago(alert.createdAt.toLocal()),
                      style: TextStyle(fontSize: 11.5, color: p.textGrey),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: tr('Delete'),
            icon: Icon(Icons.delete_outline_rounded, color: p.textGrey),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _CowPickerSheet extends StatefulWidget {
  _CowPickerSheet({required this.cows, required this.selected});

  final List<Cow> cows;
  final String? selected;

  @override
  State<_CowPickerSheet> createState() => _CowPickerSheetState();
}

class _CowPickerSheetState extends State<_CowPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final q = _query.trim().toLowerCase();
    final cows = [
      for (final c in widget.cows)
        if (q.isEmpty ||
            c.id.toLowerCase().contains(q) ||
            c.breed.toLowerCase().contains(q))
          c,
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          12 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.65,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Choose a cow'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: p.textDark,
                ),
              ),
              SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: tr('Search by ID or breed'),
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              SizedBox(height: 10),
              Expanded(
                child: cows.isEmpty
                    ? Center(
                        child: Text(
                          widget.cows.isEmpty
                              ? tr('No cows registered yet.')
                              : tr('No match.'),
                          style: TextStyle(color: p.textGrey),
                        ),
                      )
                    : ListView.separated(
                        itemCount: cows.length,
                        separatorBuilder: (_, index) =>
                            Divider(height: 1, color: p.line),
                        itemBuilder: (context, i) {
                          final c = cows[i];
                          final selected = c.id == widget.selected;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CowAvatar(c, size: 42),
                            title: Text(
                              c.id,
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${c.breed} · ${c.weightKg.toStringAsFixed(0)} ${tr('kg')}',
                            ),
                            trailing: selected
                                ? Icon(Icons.check_circle_rounded,
                                    color: p.primary)
                                : null,
                            onTap: () => Navigator.pop(context, c.id),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
