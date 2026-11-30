import '../core/sa_strings.dart';
import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/alert_service.dart';
import '../services/api_client.dart';
import 'action_animation.dart';
import 'app_dialog.dart';

Future<void> showInstructionSheet(
  BuildContext context, {
  Cow? cow,
  String? presetAction,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.pal.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _Sheet(cow: cow, presetAction: presetAction),
    );

class _Sheet extends StatefulWidget {
  _Sheet({required this.cow, required this.presetAction});

  final Cow? cow;
  final String? presetAction;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  final _messageController = TextEditingController();
  String _severity = 'info';
  late String _action = widget.presetAction ?? 'none';
  bool _isSending = false;
  bool _sent = false;
  String? _errorMessage;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _messageController.text.trim();
    if (_isSending) return;
    if (message.isEmpty) {
      setState(() => _errorMessage = AppStrings.alertMessageRequired);
      return;
    }

    final ok = await showConfirmDialog(
      context,
      kind: ConfirmKind.send,
      title: tr('Send this alert?'),
      message: widget.cow == null
          ? tr('This alert will be sent to all farmers.')
          : tr('This alert about cow {id} will be sent to all farmers.', {
              'id': widget.cow!.id,
            }),
      confirmLabel: tr('Send alert'),
    );
    if (!ok || !mounted) return;

    setState(() {
      _isSending = true;
      _errorMessage = null;
    });

    try {
      await AlertService.instance.createAlert(
        message: message,
        severity: _severity,
        cowId: widget.cow?.id,
        action: _action == 'none' ? null : _action,
      );
      if (mounted && _action != 'none') {
        await showActionAnimation(context, _action);
      }
      if (mounted) setState(() => _sent = true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            error.isNetworkError ? AppStrings.networkError : error.message;
      });
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppStrings.alertsTitle,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: context.pal.textDark,
                ),
              ),
              if (widget.cow != null) ...[
                SizedBox(height: 8),
                Text(
                  '${AppStrings.alertCowLabel}: ${widget.cow!.id}',
                  style: TextStyle(color: context.pal.textGrey),
                ),
              ],
              SizedBox(height: 16),
              TextField(
                controller: _messageController,
                minLines: 2,
                maxLines: 4,
                readOnly: _isSending || _sent,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: AppStrings.alertMessageLabel,
                  alignLabelWithHint: true,
                ),
              ),
              SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _severity,
                decoration: InputDecoration(
                  labelText: AppStrings.alertSeverityLabel,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'info',
                    child: Text(AppStrings.alertSeverityInfo),
                  ),
                  DropdownMenuItem(
                    value: 'warning',
                    child: Text(AppStrings.alertSeverityWarning),
                  ),
                  DropdownMenuItem(
                    value: 'critical',
                    child: Text(AppStrings.alertSeverityCritical),
                  ),
                ],
                onChanged: _isSending || _sent
                    ? null
                    : (value) {
                        if (value != null) setState(() => _severity = value);
                      },
              ),
              SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _action,
                decoration: InputDecoration(
                  labelText: AppStrings.alertActionLabel,
                ),
                items: [
                  DropdownMenuItem(
                    value: 'none',
                    child: Text(AppStrings.alertActionNone),
                  ),
                  DropdownMenuItem(
                    value: 'sell',
                    child: Text(AppStrings.alertActionSell),
                  ),
                  DropdownMenuItem(
                    value: 'vet',
                    child: Text(AppStrings.alertActionVet),
                  ),
                  DropdownMenuItem(
                    value: 'butcher',
                    child: Text(AppStrings.alertActionButcher),
                  ),
                  DropdownMenuItem(
                    value: 'weigh',
                    child: Text(AppStrings.alertActionWeigh),
                  ),
                ],
                onChanged: _isSending || _sent
                    ? null
                    : (value) {
                        if (value != null) setState(() => _action = value);
                      },
              ),
              if (_errorMessage != null) ...[
                SizedBox(height: 14),
                Text(
                  _errorMessage!,
                  style: TextStyle(color: context.pal.warn),
                ),
              ],
              if (_sent) ...[
                SizedBox(height: 14),
                Text(
                  AppStrings.alertSent,
                  style: TextStyle(
                    color: context.pal.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(AppStrings.done),
                ),
              ] else ...[
                SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _isSending ? null : _send,
                  icon: _isSending
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(Icons.send_rounded, size: 20),
                  label: Text(
                    _isSending ? AppStrings.sending : AppStrings.alertSend,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
}
