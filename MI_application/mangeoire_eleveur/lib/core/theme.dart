import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Radius scale shared by the whole app (same shapes as the admin app).
abstract final class AppRadius {
  static const double chip = 12;
  static const double button = 16;
  static const double card = 20;
  static const double dialog = 26;
  static const double sheet = 28;
}

/// Notification red, identical in light and dark.
const Color kNotifRed = Color(0xFFE53935);

/// All colours of the app, light and dark. Admin-app style, in BLUE.
class Palette {
  const Palette({
    required this.fond,
    required this.carte,
    required this.texte,
    required this.texte2,
    required this.primaire,
    required this.primaireClair,
    required this.surPrimaire,
    required this.alerte,
    required this.alerteClair,
    required this.danger,
    required this.dangerClair,
    required this.succes,
    required this.succesClair,
    required this.bordure,
    required this.ombre,
    required this.bandeau1,
    required this.bandeau2,
    required this.accent,
    required this.highlight,
    required this.navBg,
    required this.navIdle,
    required this.header,
    required this.hero,
  });

  final Color fond;
  final Color carte;
  final Color texte;
  final Color texte2;
  final Color primaire;
  final Color primaireClair;
  final Color surPrimaire;
  final Color alerte; // orange
  final Color alerteClair;
  final Color danger; // red
  final Color dangerClair;
  final Color succes; // green
  final Color succesClair;
  final Color bordure;
  final Color ombre;
  final Color bandeau1;
  final Color bandeau2;

  /// Lighter blue (gradients, active tab end colour).
  final Color accent;

  /// Bright blue: avatar on dark backgrounds, highlights.
  final Color highlight;

  /// Floating bottom bar background and its inactive icon colour.
  final Color navBg;
  final Color navIdle;

  /// Header gradient (Home, Profile) and big KPI card gradient.
  final LinearGradient header;
  final LinearGradient hero;

  static const Palette clair = Palette(
    fond: Color(0xFFF2F6FC),
    carte: Color(0xFFFFFFFF),
    texte: Color(0xFF0F2342),
    texte2: Color(0xFF52617A),
    primaire: Color(0xFF1F63D1),
    primaireClair: Color(0xFFE3EDFB),
    surPrimaire: Color(0xFFFFFFFF),
    alerte: Color(0xFFA64B00),
    alerteClair: Color(0xFFFDEBDD),
    danger: Color(0xFFB71C1C),
    dangerClair: Color(0xFFFDECEA),
    succes: Color(0xFF176B45),
    succesClair: Color(0xFFDDF4E8),
    bordure: Color(0xFFDCE6F5),
    ombre: Color(0x1A1F63D1),
    bandeau1: Color(0xFF2F78E0),
    bandeau2: Color(0xFF1B4FA6),
    accent: Color(0xFF3B8BEB),
    highlight: Color(0xFF8DBBFF),
    navBg: Color(0xFF13306B),
    navIdle: Color(0xFFA9BFE6),
    header: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF102B5F), Color(0xFF1F63D1), Color(0xFF2B70CC)],
    ),
    hero: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1F63D1), Color(0xFF4A98F0)],
    ),
  );

  static const Palette sombre = Palette(
    fond: Color(0xFF0A1220),
    carte: Color(0xFF121E33),
    texte: Color(0xFFE6EEFB),
    texte2: Color(0xFF93A6C6),
    primaire: Color(0xFF5B9BFF),
    primaireClair: Color(0xFF1A2F52),
    surPrimaire: Color(0xFF07101F),
    alerte: Color(0xFFF59E0B),
    alerteClair: Color(0xFF3A2A16),
    danger: Color(0xFFF87171),
    dangerClair: Color(0xFF3A1B1D),
    succes: Color(0xFF4CD08C),
    succesClair: Color(0xFF14352A),
    bordure: Color(0xFF22355A),
    ombre: Color(0x66000000),
    bandeau1: Color(0xFF2A5BB5),
    bandeau2: Color(0xFF163A78),
    accent: Color(0xFF8DBBFF),
    highlight: Color(0xFF6CA8FF),
    navBg: Color(0xFF16305C),
    navIdle: Color(0xFF9DB4DC),
    header: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF0B1E42), Color(0xFF15386F), Color(0xFF1F63D1)],
    ),
    hero: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1B4FA6), Color(0xFF2F7BE0)],
    ),
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? sombre : clair;
}

const String kFontFamily = 'Poppins';

ThemeData construireTheme(Palette p, Brightness luminosite) {
  OutlineInputBorder bord(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        borderSide: BorderSide(color: c, width: w),
      );
  final base = ThemeData(brightness: luminosite, useMaterial3: true);
  final schema = ColorScheme.fromSeed(
    seedColor: p.primaire,
    brightness: luminosite,
  ).copyWith(
    primary: p.primaire,
    onPrimary: p.surPrimaire,
    error: p.danger,
    surface: p.carte,
    onSurface: p.texte,
    outline: p.bordure,
    surfaceContainerLowest: p.carte,
    surfaceContainerLow: p.carte,
    surfaceContainer: p.carte,
    surfaceContainerHigh: p.carte,
    surfaceContainerHighest: p.primaireClair,
  );
  const buttonText = TextStyle(
    fontFamily: kFontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );

  return base.copyWith(
    colorScheme: schema,
    scaffoldBackgroundColor: p.fond,
    canvasColor: p.carte,
    dividerColor: p.bordure,
    textTheme: base.textTheme.apply(
      fontFamily: kFontFamily,
      bodyColor: p.texte,
      displayColor: p.texte,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: _FadePageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: p.fond,
      foregroundColor: p.texte,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: kFontFamily,
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: p.texte,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.primaire,
        foregroundColor: p.surPrimaire,
        minimumSize: const Size.fromHeight(52),
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button)),
        textStyle: buttonText,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primaire,
        foregroundColor: p.surPrimaire,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button)),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primaire,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide(color: p.bordure, width: 1.4),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button)),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.primaire,
        textStyle: const TextStyle(
            fontFamily: kFontFamily, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primaire,
      foregroundColor: p.surPrimaire,
      elevation: 2,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.carte,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: bord(p.bordure),
      enabledBorder: bord(p.bordure),
      focusedBorder: bord(p.primaire, 1.6),
      errorBorder: bord(p.danger, 1.2),
      focusedErrorBorder: bord(p.danger, 1.6),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.carte,
      selectedColor: p.primaireClair,
      checkmarkColor: p.primaire,
      side: BorderSide(color: p.bordure),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip)),
      labelStyle: TextStyle(
        fontFamily: kFontFamily,
        fontWeight: FontWeight.w500,
        color: p.texte,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : p.texte2),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.primaire : p.bordure),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.carte,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.carte,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.navBg,
      contentTextStyle: const TextStyle(
        fontFamily: kFontFamily,
        color: Colors.white,
        fontWeight: FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button)),
    ),
  );
}

/// Soft page transition (fade), like the admin app.
class _FadePageTransitionsBuilder extends PageTransitionsBuilder {
  const _FadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      FadeTransition(opacity: animation, child: child);
}

final ThemeData themeClair = construireTheme(Palette.clair, Brightness.light);
final ThemeData themeSombre = construireTheme(Palette.sombre, Brightness.dark);

/// Backward-compatible static colours used by older screens.
abstract final class AppTheme {
  static const primary = Color(0xFF1F63D1);
  static const primarySoft = Color(0xFFE3EDFB);
  static const textDark = Color(0xFF0F2342);
  static const textGrey = Color(0xFF52617A);
  static const error = Color(0xFFB71C1C);
  static const border = Color(0xFFDCE6F5);
  static const shadow = Color(0x1A1F63D1);
  static const alertInfo = Color(0xFF1F63D1);
  static const alertWarning = Color(0xFFA64B00);
  static const alertCritical = Color(0xFFB71C1C);
  static const scanAccent = Color(0xFF1F63D1);
  static const scanAccentSoft = Color(0x803B8BEB);
}

Future<void> saveThemeChoice(bool dark) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark', dark);
  } catch (_) {}
}

Future<bool> loadThemeChoice() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('dark') ?? false;
  } catch (_) {
    return false;
  }
}

class ThemeController extends ChangeNotifier {
  ThemeController._();

  static final ThemeController instance = ThemeController._();

  ThemeMode _mode = ThemeMode.light;
  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;

  Future<void> load() async {
    _mode = await loadThemeChoice() ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
  }

  Future<void> setDark(bool value) async {
    _mode = value ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    await saveThemeChoice(value);
  }
}
