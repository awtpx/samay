import 'dart:math' as math;

import 'package:flutter/material.dart';

enum AppThemeMode { light }

class SemanticStatusToken {
  const SemanticStatusToken({
    required this.text,
    required this.bg,
    required this.border,
  });

  final Color text;
  final Color bg;
  final Color border;
}

class AppThemeTokens {
  const AppThemeTokens({
    required this.mode,
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceBorder,
    required this.chipFill,
    required this.chipBorder,
    required this.inputFill,
    required this.inkPrimary,
    required this.inkBody,
    required this.inkSecondary,
    required this.inkMuted,
    required this.accent,
    required this.accentInk,
    required this.accentText,
    required this.accentSoft,
    required this.accentBorder,
    required this.heroBg,
    required this.heroText,
    required this.heroSubtext,
    required this.heroBorder,
    required this.heroChipBg,
    required this.tabBarBg,
    required this.tabBarBorder,
    required this.overlayBackdrop,
    required this.divider,
    required this.completedStatus,
    required this.dueSoonStatus,
    required this.urgentStatus,
  });

  final AppThemeMode mode;
  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceBorder;
  final Color chipFill;
  final Color chipBorder;
  final Color inputFill;
  final Color inkPrimary;
  final Color inkBody;
  final Color inkSecondary;
  final Color inkMuted;
  final Color accent;
  final Color accentInk;
  final Color accentText;
  final Color accentSoft;
  final Color accentBorder;
  final Color heroBg;
  final Color heroText;
  final Color heroSubtext;
  final Color heroBorder;
  final Color heroChipBg;
  final Color tabBarBg;
  final Color tabBarBorder;
  final Color overlayBackdrop;
  final Color divider;
  final SemanticStatusToken completedStatus;
  final SemanticStatusToken dueSoonStatus;
  final SemanticStatusToken urgentStatus;

  bool get isDark => false;
}

/// Design tokens derived from `design.md` (Light-only) with `#0070F3` default
/// primary accent: pure `#FFFFFF` canvas & cards, `#141414` primary ink,
/// `#707070` secondary text, `#878787` / `#ADADAD` muted & hero subtext,
/// `#4040400F` subtle fills, `#40404014` hairline borders, and `#FFFFFFE6`
/// translucent navigation surface.
const AppThemeTokens lightThemeTokens = AppThemeTokens(
  mode: AppThemeMode.light,
  canvas: Color(0xFFFFFFFF),
  surface: Color(0xFFFFFFFF),
  surfaceElevated: Color(0x0F404040),
  surfaceBorder: Color(0x14404040),
  chipFill: Color(0x0F404040),
  chipBorder: Color(0x14404040),
  inputFill: Color(0x0F404040),
  inkPrimary: Color(0xFF141414),
  inkBody: Color(0xFF141414),
  inkSecondary: Color(0xFF707070),
  inkMuted: Color(0xFF878787),
  accent: Color(0xFF0070F3),
  accentInk: Color(0xFFFFFFFF),
  accentText: Color(0xFF0061D5),
  accentSoft: Color(0x140070F3),
  accentBorder: Color(0x330070F3),
  heroBg: Color(0xFF0D2847),
  heroText: Color(0xFFFFFFFF),
  heroSubtext: Color(0xFFADADAD),
  heroBorder: Color(0xFF284260),
  heroChipBg: Color(0x1FEBEBEB),
  tabBarBg: Color(0xE6FFFFFF),
  tabBarBorder: Color(0x14404040),
  overlayBackdrop: Color(0x78000000),
  divider: Color(0x14404040),
  completedStatus: SemanticStatusToken(
    text: Color(0xFF29A013),
    bg: Color(0x1429A013),
    border: Color(0x3329A013),
  ),
  dueSoonStatus: SemanticStatusToken(
    text: Color(0xFFA86400),
    bg: Color(0x14A86400),
    border: Color(0x33A86400),
  ),
  urgentStatus: SemanticStatusToken(
    text: Color(0xFFE04300),
    bg: Color(0x14E04300),
    border: Color(0x33E04300),
  ),
);

class CustomThemePalette {
  const CustomThemePalette({this.primary, this.background});

  final String? primary;
  final String? background;

  bool get isEmpty =>
      (primary == null || primary!.trim().isEmpty) &&
      (background == null || background!.trim().isEmpty);

  factory CustomThemePalette.fromJson(Map<String, dynamic> json) =>
      CustomThemePalette(
        primary: json['primary']?.toString(),
        background: json['background']?.toString(),
      );

  Map<String, dynamic> toJson() => {
    if (primary != null) 'primary': primary,
    if (background != null) 'background': background,
  };
}

String? normalizeHexColor(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.trim().replaceFirst(RegExp(r'^#+'), '');
  if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) {
    return '#${cleaned.toUpperCase()}';
  }
  if (RegExp(r'^[0-9a-fA-F]{3}$').hasMatch(cleaned)) {
    final chars = cleaned.split('');
    return '#${chars[0]}${chars[0]}${chars[1]}${chars[1]}${chars[2]}${chars[2]}'
        .toUpperCase();
  }
  return null;
}

Color parseHexColor(String hex, [Color fallback = Colors.black]) {
  final norm = normalizeHexColor(hex);
  if (norm == null) return fallback;
  final val = int.tryParse('FF${norm.substring(1)}', radix: 16);
  return val != null ? Color(val) : fallback;
}

String colorToHex(Color color) {
  final r = (color.r * 255).round().clamp(0, 255);
  final g = (color.g * 255).round().clamp(0, 255);
  final b = (color.b * 255).round().clamp(0, 255);
  return '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}'
      .toUpperCase();
}

({double h, double s, double v}) hexToHsv(String hex) {
  final c = parseHexColor(hex);
  final hsv = HSVColor.fromColor(c);
  return (h: hsv.hue, s: hsv.saturation, v: hsv.value);
}

String hsvToHex(double h, double s, double v) {
  final hsv = HSVColor.fromAHSV(
    1.0,
    ((h % 360) + 360) % 360,
    s.clamp(0.0, 1.0),
    v.clamp(0.0, 1.0),
  );
  return colorToHex(hsv.toColor());
}

Color mixColors(Color a, Color b, double t) {
  return Color.lerp(a, b, t.clamp(0.0, 1.0)) ?? a;
}

double contrastRatioColors(Color a, Color b) {
  final lumA = a.computeLuminance();
  final lumB = b.computeLuminance();
  final lighter = math.max(lumA, lumB);
  final darker = math.min(lumA, lumB);
  return (lighter + 0.05) / (darker + 0.05);
}

Color getContrastingTextColor(
  Color background, {
  Color darkInk = const Color(0xFF141414),
  Color lightInk = const Color(0xFFFFFFFF),
}) {
  return contrastRatioColors(background, darkInk) >=
          contrastRatioColors(background, lightInk)
      ? darkInk
      : lightInk;
}

Color _ensureReadableAccentText(Color accent, Color surface) {
  if (contrastRatioColors(accent, surface) >= 4.5) return accent;
  const target = Color(0xFF141414);
  for (var step = 1; step <= 10; step += 1) {
    final candidate = mixColors(accent, target, step * 0.09);
    if (contrastRatioColors(candidate, surface) >= 4.8) return candidate;
  }
  return target;
}

AppThemeTokens buildThemeTokens([
  AppThemeMode mode = AppThemeMode.light,
  CustomThemePalette? custom,
]) {
  const base = lightThemeTokens;
  final customPrimaryHex = normalizeHexColor(custom?.primary);
  final customBgHex = normalizeHexColor(custom?.background);
  if (customPrimaryHex == null && customBgHex == null) return base;

  final canvas = customBgHex != null
      ? parseHexColor(customBgHex, base.canvas)
      : base.canvas;

  // Keep card surfaces white/clean over custom light canvases while ensuring legibility.
  final hasLightBg =
      getContrastingTextColor(
        canvas,
        darkInk: const Color(0xFF141414),
        lightInk: Colors.white,
      ) ==
      const Color(0xFF141414);
  final safeCanvas = hasLightBg ? canvas : mixColors(canvas, Colors.white, 0.85);

  final surface = customBgHex != null
      ? mixColors(safeCanvas, Colors.white, 0.85)
      : base.surface;
  const surfaceElevated = Color(0x0F404040);
  const surfaceBorder = Color(0x14404040);
  const chipFill = Color(0x0F404040);
  const chipBorder = Color(0x14404040);
  const inputFill = Color(0x0F404040);

  final accent = customPrimaryHex != null
      ? parseHexColor(customPrimaryHex, base.accent)
      : base.accent;
  final accentInk = getContrastingTextColor(accent);
  final accentText = _ensureReadableAccentText(accent, surface);
  final softSeed = contrastRatioColors(accent, safeCanvas) < 2.2
      ? accentText
      : accent;
  final accentSoft = customPrimaryHex != null
      ? softSeed.withValues(alpha: 0.08)
      : base.accentSoft;
  final accentBorder = customPrimaryHex != null
      ? softSeed.withValues(alpha: 0.20)
      : base.accentBorder;

  final heroBg = customPrimaryHex != null
      ? mixColors(const Color(0xFF141414), accent, 0.34)
      : base.heroBg;

  final tabBarBg = surface.withValues(alpha: 0.90);

  return AppThemeTokens(
    mode: AppThemeMode.light,
    canvas: safeCanvas,
    surface: surface,
    surfaceElevated: surfaceElevated,
    surfaceBorder: surfaceBorder,
    chipFill: chipFill,
    chipBorder: chipBorder,
    inputFill: inputFill,
    inkPrimary: base.inkPrimary,
    inkBody: base.inkBody,
    inkSecondary: base.inkSecondary,
    inkMuted: base.inkMuted,
    accent: accent,
    accentInk: accentInk,
    accentText: accentText,
    accentSoft: accentSoft,
    accentBorder: accentBorder,
    heroBg: heroBg,
    heroText: Colors.white,
    heroSubtext: base.heroSubtext,
    heroBorder: customPrimaryHex != null
        ? mixColors(heroBg, Colors.white, 0.14)
        : base.heroBorder,
    heroChipBg: base.heroChipBg,
    tabBarBg: tabBarBg,
    tabBarBorder: surfaceBorder,
    overlayBackdrop: base.overlayBackdrop,
    divider: base.divider,
    completedStatus: base.completedStatus,
    dueSoonStatus: base.dueSoonStatus,
    urgentStatus: base.urgentStatus,
  );
}
