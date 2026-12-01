// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mangeoire_eleveur/core/l10n.dart';
import 'package:mangeoire_eleveur/main.dart';
import 'package:mangeoire_eleveur/models/models.dart';
import 'package:mangeoire_eleveur/widgets/bouton_theme.dart';
import 'package:mangeoire_eleveur/widgets/common.dart';

void main() {
  test('Feeder.fromJson defaults missing and malformed fields', () {
    final feeder = Feeder.fromJson({
      'capacity_g': 'invalid',
      'current_quantity_g': <String, dynamic>{},
      'level_pct': null,
      'last_refill_at': 'invalid date',
      'online': 'true',
      'status': 12,
    });

    expect(feeder.id, '');
    expect(feeder.name, '');
    expect(feeder.capacityG, 0);
    expect(feeder.currentG, 0);
    expect(feeder.levelPct, 0);
    expect(feeder.lastRefillAt, isNull);
    expect(feeder.online, isFalse);
    expect(feeder.status, 'critical');
  });

  test('AlertItem parses done state and timestamp', () {
    final done = AlertItem.fromJson({
      'id': 'alert-1',
      'type': 'custom_message',
      'message': 'Task',
      'done': true,
      'done_at': '2026-12-01T10:00:00Z',
    });
    final pending = AlertItem.fromJson({
      'id': 'alert-2',
      'type': 'custom_message',
      'message': 'Task',
      'done': 'true',
    });

    expect(done.done, isTrue);
    expect(done.doneAt, DateTime.parse('2026-12-01T10:00:00Z').toLocal());
    expect(pending.done, isFalse);
    expect(pending.doneAt, isNull);
  });

  testWidgets('Action strings and directionality work in all languages',
      (WidgetTester tester) async {
    TextDirection? textDirection;

    Widget localizedApp(Locale locale) => MaterialApp(
          locale: locale,
          supportedLocales: AppL10n.supported,
          localizationsDelegates: const [
            AppL10nDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) {
              textDirection = Directionality.of(context);
              return Text(context.t('done_tip'));
            },
          ),
        );

    await tester.pumpWidget(localizedApp(const Locale('fr')));
    expect(find.text('Marquer comme fait'), findsOneWidget);
    expect(textDirection, TextDirection.ltr);

    await tester.pumpWidget(localizedApp(const Locale('en')));
    expect(find.text('Mark as done'), findsOneWidget);
    expect(textDirection, TextDirection.ltr);

    await tester.pumpWidget(localizedApp(const Locale('ar')));
    expect(find.text('تم التنفيذ'), findsOneWidget);
    expect(textDirection, TextDirection.rtl);
  });

  testWidgets('Language menu switches and persists the selected language',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = LangController.instance;
    await controller.set('fr');
    addTearDown(() => controller.set('fr'));

    TextDirection? textDirection;
    await tester.pumpWidget(
      ValueListenableBuilder<Locale>(
        valueListenable: controller.locale,
        builder: (context, locale, _) => MaterialApp(
          locale: locale,
          supportedLocales: AppL10n.supported,
          localizationsDelegates: const [
            AppL10nDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            appBar: AppBar(actions: const [LangIconButton()]),
            body: Builder(
              builder: (context) {
                textDirection = Directionality.of(context);
                return Text(context.t('app_name'));
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Smart Feeder'), findsOneWidget);
    expect(textDirection, TextDirection.ltr);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('المغذي الذكي'), findsOneWidget);
    expect(textDirection, TextDirection.rtl);

    controller.locale.value = const Locale('fr');
    await controller.load();
    expect(controller.locale.value.languageCode, 'ar');
  });

  testWidgets('Profile language chips switch from French to English to Arabic',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = LangController.instance;
    await controller.set('fr');
    addTearDown(() => controller.set('fr'));

    TextDirection? textDirection;
    await tester.pumpWidget(
      ValueListenableBuilder<Locale>(
        valueListenable: controller.locale,
        builder: (context, locale, _) => MaterialApp(
          locale: locale,
          supportedLocales: AppL10n.supported,
          localizationsDelegates: const [
            AppL10nDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Column(
              children: [
                const LangSwitch(),
                Builder(
                  builder: (context) {
                    textDirection = Directionality.of(context);
                    return Text(context.t('app_name'));
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Mangeoire Intelligente'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Smart Feeder'), findsOneWidget);
    expect(textDirection, TextDirection.ltr);

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text('المغذي الذكي'), findsOneWidget);
    expect(textDirection, TextDirection.rtl);
  });

  testWidgets('Dates and decimal numbers follow the selected locale',
      (WidgetTester tester) async {
    await initializeDateFormatting();

    Widget formattedApp(Locale locale) => MaterialApp(
          locale: locale,
          supportedLocales: AppL10n.supported,
          localizationsDelegates: const [
            AppL10nDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) => Text(
              '${formatDate(context, DateTime(2026, 5, 4))}|'
              '${formatNumber(context, 1234.5, decimalDigits: 2)}',
            ),
          ),
        );

    await tester.pumpWidget(formattedApp(const Locale('en')));
    expect(find.text('5/4/2026|1,234.50'), findsOneWidget);

    await tester.pumpWidget(formattedApp(const Locale('fr')));
    final french = tester.widget<Text>(find.byType(Text)).data!;
    expect(french, startsWith('04/05/2026|'));
    expect(french, contains(',50'));
  });

  testWidgets('App builds', (WidgetTester tester) async {
    await tester.pumpWidget(const MangeoireEleveurApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(MaterialApp), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
