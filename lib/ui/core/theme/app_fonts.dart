import 'package:flutter/material.dart';

import 'app_tokens.dart';

const String dmSansFontFamily = 'DMSans';
const String monoFontFamily = 'JetBrainsMono';

class AppFontStyles {
  static TextStyle style({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    bool tabularNums = false,
    bool mono = false,
  }) {
    final features = tabularNums
        ? const [FontFeature.tabularFigures()]
        : null;

    return TextStyle(
      fontFamily: mono ? monoFontFamily : dmSansFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: features,
    );
  }

  static ThemeData buildMaterialTheme(
    Color canvas,
    Color surface,
    Color accent,
    Color inkPrimary, {
    bool isDark = false,
  }) {
    final base = isDark ? ThemeData.dark() : ThemeData.light();
    final borderCol =
        isDark ? const Color(0x1AFFFFFF) : const Color(0x14404040);
    final fillCol =
        isDark ? const Color(0xFF111319) : const Color(0x0F404040);
    final onAccent = getContrastingTextColor(accent);

    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      colorScheme: (isDark ? const ColorScheme.dark() : const ColorScheme.light())
          .copyWith(
            primary: accent,
            onPrimary: onAccent,
            surface: surface,
            onSurface: inkPrimary,
          ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      textTheme: base.textTheme.apply(
        fontFamily: dmSansFontFamily,
        bodyColor: inkPrimary,
        displayColor: inkPrimary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: const StadiumBorder(),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const StadiumBorder(),
          side: BorderSide(color: borderCol),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
        side: BorderSide(color: borderCol),
        backgroundColor: fillCol,
        selectedColor: accent,
        labelStyle: TextStyle(
          fontFamily: dmSansFontFamily,
          color: inkPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: dmSansFontFamily,
          color: onAccent,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fillCol,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderCol),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderCol),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: inkPrimary, width: 1.2),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? onAccent
              : (isDark ? const Color(0xFFA1A1AA) : const Color(0xFF878787)),
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? accent
              : (isDark ? const Color(0x26FFFFFF) : const Color(0x1F404040)),
        ),
      ),
    );
  }
}
