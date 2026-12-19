import 'package:material_ui/material_ui.dart';

class C {
  static const bg = Color(0xFF0F1115);
  static const surface = Color(0xFF171A20);
  static const ink = Color(0xFFECEEF2);
  static const muted = Color(0xFF9AA1AE);
  static const line = Color(0xFF2A2F38);
  static const accent = Color(0xFFFF7A3D);
}

ThemeData buildTheme() => ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: C.bg,
      colorScheme: const ColorScheme.dark(
        primary: C.accent,
        surface: C.surface,
        onSurface: C.ink,
      ),
      dividerColor: C.line,
    );
