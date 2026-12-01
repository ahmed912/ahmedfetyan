import 'package:material_ui/material_ui.dart';

class C {
  static const bg = Color(0xFF0F1115);
  static const surface = Color(0xFF171A20);
  static const ink = Color(0xFFECEEF2);
  static const muted = Color(0xFF9AA1AE);
  static const line = Color(0xFF2A2F38);
  static const accent = Color(0xFFFF7A3D);
  static const accentSoft = Color(0xFF3A2118);
  static const good = Color(0xFF51CF66);
  static const goodSoft = Color(0xFF16301C);
  static const warn = Color(0xFFF2B740);
  static const bad = Color(0xFFFF6B6B);
  static const badSoft = Color(0xFF3A1818);
}

const _bodyFallback = ['IBMPlexSansArabic'];

TextStyle bodyStyle({double size = 15, FontWeight w = FontWeight.w400, Color color = C.ink}) =>
    TextStyle(
        fontFamily: 'IBMPlexSans',
        fontFamilyFallback: _bodyFallback,
        fontSize: size,
        fontWeight: w,
        color: color);

TextStyle headStyle({double size = 24, Color color = C.ink}) => TextStyle(
    fontFamily: 'BricolageGrotesque',
    fontFamilyFallback: _bodyFallback,
    fontSize: size,
    fontWeight: FontWeight.w700,
    color: color);

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
      primary: C.accent,
      onPrimary: C.bg,
      surface: C.surface,
      onSurface: C.ink,
      error: C.bad,
    ),
    dividerColor: C.line,
    fontFamily: 'IBMPlexSans',
    fontFamilyFallback: _bodyFallback,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.surface,
      hintStyle: bodyStyle(color: C.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: C.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: C.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: C.accent),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: C.accent,
        foregroundColor: C.bg,
        minimumSize: const Size(44, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
  );
}
