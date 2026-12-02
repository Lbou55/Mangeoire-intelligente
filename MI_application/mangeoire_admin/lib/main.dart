import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/sa_strings.dart';
import 'core/strings.dart';
import 'core/theme.dart';
import 'core/theme_reveal.dart';
import 'screens/auth/change_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/subscription_expired_screen.dart';
import 'screens/shell.dart';
import 'screens/superadmin/sa_shell.dart';
import 'services/api_client.dart';
import 'services/session.dart';
import 'native/admin_native.dart';
import 'core/config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'widgets/loading.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.instance.load();
  await SaLang.instance.load();
  runApp(AdminApp());
}

class MyApp extends AdminApp {
  MyApp({super.key}) : super();
}

class AdminApp extends StatefulWidget {
  AdminApp({super.key});

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  /// Écran affiché ; `null` = chargement initial (loader de marque).
  Widget? _screen;

  @override
  void initState() {
    super.initState();
    ApiClient.instance.onAuthError = _handleApiError;
    _refreshScreen();
  }

  Widget _loginScreen({String? message}) => LoginScreen(
        key: ValueKey(message),
        initialMessage: message,
        onAuthenticated: _refreshScreen,
      );

  Widget _changePasswordScreen() => ChangePasswordScreen(
        onLogout: _logout,
        onPasswordChanged: _routeForUser,
      );

  Widget _subscriptionExpiredScreen() => SubscriptionExpiredScreen(
        onLogout: _logout,
        onAuthError: _handleApiError,
        onUserRefreshed: _routeForUser,
      );

  Future<Widget> _resolveScreen() async {
    final token = await Session.instance.readToken();
    if (token == null || token.isEmpty) return _loginScreen();

    try {
      final user = await ApiClient.instance.get<Map<String, dynamic>>(
        '/auth/me',
        handleAuthErrors: false,
      );
      Session.instance.setCurrentUser(user);
      return _screenForUser(user);
    } on ApiException catch (error) {
      return _screenForStartupError(error);
    }
  }

  Future<Widget> _screenForUser(Map<String, dynamic> user) async {
    final role = user['role'];
    if (role != 'admin' && role != 'superadmin') {
      await Session.instance.clear();
      return _loginScreen(message: AppStrings.invalidEmailOrPassword);
    }

    if (user['must_change_password'] == true) {
      return _changePasswordScreen();
    }

    // Le super administrateur n'a pas d'abonnement : espace dédié.
    if (role == 'superadmin') {
      return SuperShell(onLogout: _logout);
    }

    final subscription = await ApiClient.instance.get<Map<String, dynamic>>(
      '/subscription/me',
      handleAuthErrors: false,
    );
    // Le serveur renvoie `active` (bool) ; `status` est gardé par compatibilité.
    if (subscription['status'] == 'expired' || subscription['active'] == false) {
      return _subscriptionExpiredScreen();
    }

    if (defaultTargetPlatform == TargetPlatform.android && user['id'] != null) {
      final token = await Session.instance.readToken();
      if (token != null && token.isNotEmpty) {
        try {
          await AdminNative.configureSession(
            token: token,
            userId: user['id'].toString(),
            baseUrl: API_BASE_URL,
          );
        } on PlatformException {
          // Notifications can be enabled later by granting Android permission.
        } on MissingPluginException {
          // Keep non-Android and older installations usable.
        }
      }
    }

    return Shell(onLogout: _logout);
  }

  Future<Widget> _screenForStartupError(ApiException error) async {
    if (error.statusCode == 401) {
      await Session.instance.clear();
      return _loginScreen(message: AppStrings.sessionExpired);
    }
    if (error.statusCode == 402) return _subscriptionExpiredScreen();
    if (_isPasswordChangeRequired(error)) return _changePasswordScreen();
    return _StartupErrorScreen(
      key: ValueKey('startup-error'),
      message: error.message,
      onRetry: _retry,
    );
  }

  bool _isPasswordChangeRequired(ApiException error) =>
      error.statusCode == 403 &&
      (error.error == 'password_change_required' ||
          error.detail?.trim().toLowerCase() == 'password change required');

  Future<void> _handleApiError(ApiException error) async {
    if (error.statusCode == 401) {
      await Session.instance.clear();
      _redirectToRoot();
      _showScreen(_loginScreen(message: AppStrings.sessionExpired));
      return;
    }
    if (error.statusCode == 402 &&
        Session.instance.currentUser.value?['role'] == 'admin') {
      _redirectToRoot();
      _showScreen(_subscriptionExpiredScreen());
      return;
    }
    if (_isPasswordChangeRequired(error)) {
      _redirectToRoot();
      _showScreen(_changePasswordScreen());
    }
  }

  void _redirectToRoot() {
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  Future<void> _routeForUser(Map<String, dynamic> user) async {
    try {
      final screen = await _screenForUser(user);
      if (!mounted) return;
      _showScreen(screen);
    } on ApiException catch (error) {
      await _handleApiError(error);
      if (error.statusCode != 401 &&
          error.statusCode != 402 &&
          !_isPasswordChangeRequired(error)) {
        _showScreen(
          _StartupErrorScreen(
            key: ValueKey('startup-error'),
            message: error.message,
            onRetry: _retry,
          ),
        );
      }
    }
  }

  Future<void> _logout() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      try { await AdminNative.clearSession(); } on PlatformException { }
      on MissingPluginException { }
    }
    await Session.instance.clear();
    _refreshScreen();
  }

  void _showScreen(Widget screen) {
    if (!mounted) return;
    setState(() => _screen = screen);
  }

  /// « Réessayer » : on repasse par le loader pour voir que ça recharge.
  void _retry() {
    setState(() => _screen = null);
    _refreshScreen();
  }

  Future<void> _refreshScreen() async {
    final Widget screen;
    try {
      screen = await _resolveScreen();
    } catch (_) {
      _showScreen(
        _StartupErrorScreen(
          key: ValueKey('startup-error'),
          message: AppStrings.startupError,
          onRetry: _retry,
        ),
      );
      return;
    }
    _showScreen(screen);
  }

  @override
  void dispose() {
    ApiClient.instance.onAuthError = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([
          ThemeController.instance,
          SaLang.instance,
        ]),
        builder: (context, _) => MaterialApp(
          navigatorKey: navigatorKey,
          title: 'Smart Élevage',
          debugShowCheckedModeBanner: false,
          locale: SaLang.instance.locale,
          supportedLocales: [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeController.instance.mode,
          themeAnimationDuration: Duration.zero,
          builder: (context, child) => ThemeReveal(
            key: ThemeReveal.revealKey,
            child: ListenableBuilder(
              listenable: Listenable.merge(
                [SaLang.instance, Session.instance.currentUser],
              ),
              builder: (context, _) => Directionality(
                textDirection: SaLang.instance.direction,
                child: child ?? SizedBox.shrink(),
              ),
            ),
          ),
          // Fondu doux entre le loader, la connexion et l'app (plus de
          // coupure brutale ni de spinner qui clignote).
          home: AnimatedSwitcher(
            duration: Duration(milliseconds: 220),
            child: _screen ??
                Scaffold(
                  key: ValueKey('startup-loader'),
                  body: AppLoader(),
                ),
          ),
        ),
      );
}

class _StartupErrorScreen extends StatelessWidget {
  _StartupErrorScreen({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.pal.textDark),
                  ),
                  SizedBox(height: 18),
                  FilledButton(
                    onPressed: onRetry,
                    child: Text(AppStrings.retry),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
