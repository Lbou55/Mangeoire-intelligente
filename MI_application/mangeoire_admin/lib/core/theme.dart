import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Rouge des notifications / alertes : identique en mode clair et sombre.
const Color kNotifRed = Color(0xFFE53935);

/// Échelle de rayons unique pour toute l'app (même forme partout).
abstract final class AppRadius {
  static const double chip = 12;
  static const double button = 16;
  static const double card = 20;
  static const double dialog = 26;
  static const double sheet = 28;
}

/// Palette verte : vert foncé (primaire), vert clair (accent), touches de marron
/// (secondaire) et rouge réservé aux alertes / suppressions / déconnexion.
class AppPalette {
  const AppPalette({
    required this.primary,
    required this.accent,
    required this.highlight,
    required this.secondary,
    required this.primarySoft,
    required this.bg,
    required this.surface,
    required this.textDark,
    required this.textGrey,
    required this.line,
    required this.warn,
    required this.amber,
    required this.amberSoft,
    required this.danger,
    required this.dangerSoft,
    required this.navBg,
    required this.header,
    required this.hero,
  });

  final Color primary;
  final Color accent;

  /// Vert clair vif : onglet actif, avatar sur fond sombre.
  final Color highlight;

  /// Marron pour les éléments secondaires.
  final Color secondary;
  final Color primarySoft;
  final Color bg;
  final Color surface;
  final Color textDark;
  final Color textGrey;
  final Color line;
  final Color warn;
  final Color amber;
  final Color amberSoft;
  final Color danger;
  final Color dangerSoft;

  /// Fond du menu du bas.
  final Color navBg;

  /// Dégradé des en-têtes (Accueil, Profil).
  final LinearGradient header;

  /// Dégradé de la grande carte KPI.
  final LinearGradient hero;

  static const light = AppPalette(
    primary: Color(0xFF1F6B45),
    accent: Color(0xFF3FA66B),
    highlight: Color(0xFF7ACB8A),
    secondary: Color(0xFF8B5E3C),
    primarySoft: Color(0xFFE3F3E6),
    bg: Color(0xFFF3F7F2),
    surface: Color(0xFFFFFFFF),
    textDark: Color(0xFF1B2B21),
    textGrey: Color(0xFF5E7165),
    line: Color(0xFFDCE7DD),
    warn: Color(0xFFD97706),
    amber: Color(0xFF8B5E3C),
    amberSoft: Color(0xFFF4EADF),
    danger: Color(0xFFD32F2F),
    dangerSoft: Color(0xFFFDECEA),
    navBg: Color(0xFF16402B),
    header: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF123D29), Color(0xFF1F6B45), Color(0xFF3FA66B)],
    ),
    hero: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1F6B45), Color(0xFF4DB57A)],
    ),
  );

  static const dark = AppPalette(
    primary: Color(0xFF4DB57A),
    accent: Color(0xFF7ACB8A),
    highlight: Color(0xFF5FC083),
    secondary: Color(0xFFC9A27E),
    primarySoft: Color(0xFF1A3226),
    bg: Color(0xFF0B140F),
    surface: Color(0xFF121E17),
    textDark: Color(0xFFE6F2E9),
    textGrey: Color(0xFF93A99A),
    line: Color(0xFF223529),
    warn: Color(0xFFF59E0B),
    amber: Color(0xFFC9A27E),
    amberSoft: Color(0xFF2E241B),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF3A1B1D),
    navBg: Color(0xFF173626),
    header: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF0C2A1C), Color(0xFF14412B), Color(0xFF1F6B45)],
    ),
    hero: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1B5E3B), Color(0xFF2F8F5B)],
    ),
  );
}

extension AppPaletteContext on BuildContext {
  /// Couleurs de l'app selon le thème courant (clair / sombre).
  AppPalette get pal => Theme.of(this).brightness == Brightness.dark
      ? AppPalette.dark
      : AppPalette.light;

  /// Couleur du texte / des icônes posés sur la couleur primaire.
  Color get onPrimary => Theme.of(this).brightness == Brightness.dark
      ? const Color(0xFF07140D)
      : Colors.white;
}

/// Gère le mode clair/sombre et le sauvegarde sur l'appareil.
class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  static const _key = 'theme_mode_dark';

  ThemeMode _mode = ThemeMode.light;
  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _mode = (prefs.getBool(_key) ?? false) ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {
      _mode = ThemeMode.light;
    }
  }

  Future<void> setDark(bool value) async {
    _mode = value ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, value);
    } catch (_) {}
  }
}

class AppTheme {
  static const String fontFamily = 'Poppins';

  static ThemeData get light => _build(AppPalette.light, Brightness.light);
  static ThemeData get dark => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette p, Brightness b) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        borderSide: BorderSide(color: c, width: w));
    final scheme = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: b,
    ).copyWith(
      primary: p.primary,
      error: p.danger,
      surface: p.surface,
      onSurface: p.textDark,
      outline: p.line,
      surfaceContainerLowest: p.surface,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface,
      surfaceContainerHighest: p.primarySoft,
    );
    final base = ThemeData(brightness: b, useMaterial3: true);
    final text = base.textTheme
        .apply(
          fontFamily: fontFamily,
          bodyColor: p.textDark,
          displayColor: p.textDark,
        )
        .copyWith();
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      fontFamily: fontFamily,
      textTheme: text,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.surface,
      dividerColor: p.line,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: SmoothPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        foregroundColor: p.textDark,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: p.textDark,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.navBg,
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor:
              b == Brightness.dark ? const Color(0xFF07140D) : Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.primary,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: p.line, width: 1.4),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: const TextStyle(
              fontFamily: fontFamily, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: border(p.line),
        enabledBorder: border(p.line),
        focusedBorder: border(p.primary, 1.6),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.primarySoft,
        checkmarkColor: p.primary,
        side: BorderSide(color: p.line),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontWeight: FontWeight.w500,
          color: p.textDark,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : p.textGrey),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.primary : p.line),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 66,
        indicatorColor: p.primary,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
      ),
    );
  }
}

/// Transition de page douce (Android) : la nouvelle page monte légèrement en
/// fondu, l'ancienne recule très peu. Pas de rebond, pas de coupure.
class SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(opacity: animation, child: child);
  }
}
