// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class TafuColors {
  static const ink = Color(0xFF19251E);
  static const brandInk = Color(0xFF12201A);
  static const green = Color(0xFF16462E);
  static const greenDark = Color(0xFF0C3623);
  static const cream = Color(0xFFF8F4ED);
  static const paper = Color(0xFFFFFAF2);
  static const paperWarm = Color(0xFFEEE5D5);
  static const accent = Color(0xFF982F13);
  static const accentLine = Color(0xFFB34D32);
  static const rust = Color(0xFF773B2C);
  static const rustDark = Color(0xFF5E2D21);
  static const peachBg = Color(0xFFF1DED1);
  static const line = Color(0xFFD9CABB);
  static const borderMuted = Color(0xFFA3A89D);
  static const filterBorder = Color(0xFF6D8978);
  static const muted = Color(0xFF545B52);
  static const placeholderBg = Color(0xFFE8DAC4);
  static const placeholderFg = Color(0xFF4B654F);
  static const errorBg = Color(0xFFEEE5DA);
  static const errorFg = Color(0xFF802514);
  static const savedBg = Color(0xFFE5ECDF);
  static const savedFg = Color(0xFF0C3623);
  static const onGreen = Color(0xFFFFFDF5);
}

class TafuTheme {
  static const String serifFont = 'Georgia';

  static TextStyle serif(
    double size, {
    FontWeight weight = FontWeight.w700,
    Color color = TafuColors.ink,
    double letterSpacing = -0.5,
    double? height,
  }) {
    return TextStyle(
      fontFamily: serifFont,
      fontFamilyFallback: const ['Times New Roman', 'serif'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: TafuColors.cream,
      colorScheme: const ColorScheme.light(
        primary: TafuColors.green,
        onPrimary: TafuColors.onGreen,
        secondary: TafuColors.rust,
        onSecondary: TafuColors.paper,
        surface: TafuColors.paper,
        onSurface: TafuColors.ink,
        error: TafuColors.errorFg,
        onError: Colors.white,
        outline: TafuColors.line,
      ),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: TafuColors.ink,
        displayColor: TafuColors.ink,
      ),
      dividerTheme: const DividerThemeData(
        color: TafuColors.line,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: TafuColors.paper,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: TafuColors.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: TafuColors.paper,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Color(0xFFAAA99B)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Color(0xFFAAA99B)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: TafuColors.green, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: TafuColors.errorFg),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: TafuColors.green,
          foregroundColor: TafuColors.onGreen,
          disabledBackgroundColor: TafuColors.green.withValues(alpha: 0.45),
          disabledForegroundColor: TafuColors.onGreen.withValues(alpha: 0.8),
          elevation: 0,
          minimumSize: const Size(0, 45),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: TafuColors.greenDark,
          backgroundColor: Colors.transparent,
          side: const BorderSide(color: TafuColors.borderMuted),
          minimumSize: const Size(0, 45),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? TafuColors.green : null,
        ),
      ),
    );
  }
}
