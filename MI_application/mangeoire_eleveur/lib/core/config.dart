/// Server address. After deploying on Render, either edit [defaultValue]
/// or build with:  flutter run --dart-define=API_BASE_URL=https://xxx.onrender.com
class AppConfig {
  AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://mangeoire-server.onrender.com',
  );

  static String get wsBaseUrl {
    final uri = Uri.parse(apiBaseUrl);
    return uri.replace(scheme: uri.scheme == 'https' ? 'wss' : 'ws').origin;
  }

  static Uri uri(String path, [Map<String, dynamic>? query]) {
    final base = Uri.parse(apiBaseUrl);
    return base.replace(
      path: '${base.path.replaceAll(RegExp(r'/+$'), '')}$path',
      queryParameters: query == null
          ? null
          : {
              for (final e in query.entries)
                if (e.value != null) e.key: '${e.value}'
            },
    );
  }

  /// WebSocket address (http -> ws, https -> wss).
  static Uri wsUri(String path, Map<String, String> query) {
    final base = Uri.parse(apiBaseUrl);
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '${base.path.replaceAll(RegExp(r'/+$'), '')}$path',
      queryParameters: query,
    );
  }

  static const Duration requestTimeout = Duration(seconds: 60);
  static const Duration wakingHintAfter = Duration(seconds: 5);
}
