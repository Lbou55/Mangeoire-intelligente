import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/l10n.dart';
import 'core/nav.dart';
import 'core/theme.dart';
import 'core/theme_reveal.dart';
import 'screens/register_page.dart';
import 'screens/startup_page.dart';
import 'services/live_service.dart';
import 'services/api_client.dart';
import 'services/session.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  await LangController.instance.load();
  await ThemeController.instance.load();
  runApp(const MangeoireEleveurApp());
}

class MangeoireEleveurApp extends StatefulWidget {
  const MangeoireEleveurApp({super.key});
  @override
  State<MangeoireEleveurApp> createState() => _MangeoireEleveurAppState();
}

class _MangeoireEleveurAppState extends State<MangeoireEleveurApp> {
  StreamSubscription<AuthEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = Session.instance.events.listen(_onAuthEvent);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _onAuthEvent(AuthEvent e) async {
    switch (e) {
      case AuthEvent.loggedOut:
        LiveService.instance.stop();
        await Session.instance.clear();
        resetTo(const RegisterPage(sessionEnded: true));
      case AuthEvent.passwordChangeRequired:
        break; // eleveurs have no password
      case AuthEvent.subscriptionExpired:
        showSubscriptionExpired();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) => ValueListenableBuilder<Locale>(
        valueListenable: LangController.instance.locale,
        builder: (context, locale, _) {
          return MaterialApp(
            onGenerateTitle: (context) => context.t('app_name'),
            debugShowCheckedModeBanner: false,
            navigatorKey: navigatorKey,
            theme: themeClair,
            darkTheme: themeSombre,
            themeMode: ThemeController.instance.mode,
            themeAnimationDuration: Duration.zero,
            locale: locale,
            supportedLocales: AppL10n.supported,
            localizationsDelegates: const [
              AppL10nDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => ThemeReveal(
              key: ThemeReveal.revealKey,
              child: Stack(children: [
                child ?? const SizedBox.shrink(),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Material(
                    color: Colors.transparent,
                    child: SafeArea(
                      bottom: false,
                      child: WakeBanner(
                          listenable: ApiClient.instance.serverIsWakingUp),
                    ),
                  ),
                ),
              ]),
            ),
            home: const StartupPage(),
          );
        },
      ),
    );
  }
}
