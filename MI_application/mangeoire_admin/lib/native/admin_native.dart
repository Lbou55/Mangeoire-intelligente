import 'package:flutter/services.dart';

class AdminNative {
  static const _nfc = MethodChannel('nfc/tag');
  static const _alerts = MethodChannel('alerte/notifier');
  static const _sync = MethodChannel('sync/planifier');
  static const _session = MethodChannel('session/natif');
  static const _widget = MethodChannel('admin/widget');

  static Future<String?> scanNfc() async {
    final value = await _nfc.invokeMapMethod<String, dynamic>(
      'lire', {'delai': 30},
    );
    final uid = value?['uid'];
    return uid is String && uid.isNotEmpty
        ? uid.replaceAll(RegExp(r'[:\-\s]'), '').toUpperCase()
        : null;
  }

  static Future<void> cancelNfc() => _nfc.invokeMethod<void>('annuler');
  static Future<void> openNfcSettings() => _nfc.invokeMethod<void>('parametres');

  static Future<void> configureSession({
    required String token,
    required String userId,
    required String baseUrl,
  }) async {
    await _session.invokeMethod<void>('setSession', {
      'token': token, 'baseUrl': baseUrl, 'role': 'admin',
      'userId': userId, 'language': 'fr',
    });
    final allowed = await _alerts.invokeMethod<bool>('demanderPermission') ?? false;
    if (allowed) {
      await _alerts.invokeMethod<void>('definirNotifications', {'enabled': true});
      await _sync.invokeMethod<void>('planifier');
      await _sync.invokeMethod<void>('maintenant');
    }
  }

  static Future<void> clearSession() async {
    await _sync.invokeMethod<void>('annuler');
    await _session.invokeMethod<void>('clearSession');
  }

  static Future<void> updateWidget({required int cows, required int alerts}) =>
      _widget.invokeMethod<void>('update', {'cows': cows, 'alerts': alerts});

  static Future<bool> testNotification() async {
    final allowed = await _alerts.invokeMethod<bool>('demanderPermission') ?? false;
    if (!allowed) return false;
    return await _alerts.invokeMethod<bool>('tester') ?? false;
  }

  static Future<void> checkNotificationsNow() =>
      _sync.invokeMethod<void>('maintenant');
}
