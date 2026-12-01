import 'package:flutter_test/flutter_test.dart';
import 'package:smart_elevage_admin/models/alert.dart';

Map<String, dynamic> _alertJson({
  String type = 'admin',
  String? action,
  bool done = false,
}) =>
    {
      'id': 'alert-1',
      'message': 'Please weigh this cow.',
      'severity': 'info',
      'cow_id': 'COW001',
      'admin_id': 'admin-1',
      'action': action,
      'type': type,
      'done_by': 'Farmer Name',
      'done': done,
      'done_at': '2026-12-01T12:00:00Z',
      'ref_alert_id': 'original-1',
      'status': 'unread',
      'created_at': '2026-12-01T11:55:00Z',
    };

void main() {
  test('parses completed task details and the weigh action', () {
    final alert = Alert.fromJson(
      _alertJson(type: 'task_done', action: 'weigh', done: true),
    );

    expect(alert.action, 'weigh');
    expect(alert.isTaskDone, isTrue);
    expect(alert.done, isTrue);
    expect(alert.doneBy, 'Farmer Name');
    expect(alert.doneAt, DateTime.parse('2026-12-01T12:00:00Z'));
    expect(alert.refAlertId, 'original-1');
  });

  test('preserves an unknown action without rejecting the alert', () {
    final alert = Alert.fromJson(_alertJson(action: 'custom_action'));

    expect(alert.action, 'custom_action');
  });
}
