import 'package:flutter/material.dart';

enum AlertSeverity { info, warning, critical }

extension AlertSeverityX on AlertSeverity {
  Color get color => switch (this) {
        AlertSeverity.info => Color(0xFF2E9E5B),
        AlertSeverity.warning => Color(0xFFD97706),
        AlertSeverity.critical => Color(0xFFD32F2F),
      };
}

class Alert {
  Alert({
    required this.id,
    required this.message,
    required this.severity,
    required this.cowId,
    required this.adminId,
    required this.action,
    required this.type,
    required this.doneBy,
    required this.done,
    required this.doneAt,
    required this.refAlertId,
    required this.appetiteClass,
    required this.appetitePct,
    required this.status,
    required this.createdAt,
    required this.readAt,
  });

  final String id;
  final String message;
  final AlertSeverity severity;
  final String? cowId;
  final String? adminId;
  final String? action;
  final String type;
  final String? doneBy;
  final bool done;
  final DateTime? doneAt;
  final String? refAlertId;
  final String? appetiteClass;
  final Map<String, double>? appetitePct;
  final String status;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => status == 'read';
  bool get isTaskDone => type == 'task_done';

  factory Alert.fromJson(Map<String, dynamic> json) {
    final severityName = json['severity'];
    final severity = switch (severityName) {
      'warning' => AlertSeverity.warning,
      'critical' => AlertSeverity.critical,
      'info' => AlertSeverity.info,
      _ => AlertSeverity.info,
    };
    final action = _optionalString(json, 'action');
    final status = _requiredString(json, 'status');
    if (status != 'unread' && status != 'read') {
      throw FormatException('Unknown alert status: $status');
    }

    return Alert(
      id: _requiredString(json, 'id'),
      message: _requiredString(json, 'message'),
      severity: severity,
      cowId: _optionalString(json, 'cow_id'),
      adminId: _optionalString(json, 'admin_id'),
      action: action,
      type: _requiredString(json, 'type'),
      doneBy: _optionalString(json, 'done_by'),
      done: json['done'] == true,
      doneAt: _optionalDateTime(json, 'done_at'),
      refAlertId: _optionalString(json, 'ref_alert_id'),
      appetiteClass: _optionalString(json, 'appetite_class'),
      appetitePct: _optionalNumberMap(json, 'appetite_pct'),
      status: status,
      createdAt: DateTime.parse(_requiredString(json, 'created_at')),
      readAt: _optionalDateTime(json, 'read_at'),
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Missing or invalid "$key" in alert response.');
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null || value is String) return value;
  throw FormatException('Invalid "$key" in alert response.');
}

Map<String, double>? _optionalNumberMap(
  Map<String, dynamic> json,
  String key,
) {
  final value = json[key];
  if (value == null) return null;
  if (value is! Map) {
    throw FormatException('Invalid "$key" in alert response.');
  }

  final result = <String, double>{};
  for (final entry in value.entries) {
    if (entry.key is! String || entry.value is! num) {
      throw FormatException('Invalid "$key" in alert response.');
    }
    result[entry.key as String] = (entry.value as num).toDouble();
  }
  return Map.unmodifiable(result);
}

DateTime? _optionalDateTime(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is String && value.isNotEmpty) return DateTime.parse(value);
  throw FormatException('Invalid "$key" in alert response.');
}
