import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../theme/app_tokens.dart';

class SamayLogo extends StatelessWidget {
  const SamayLogo({
    super.key,
    this.size = 32,
    this.overrideTokens,
    this.overrideMode,
    this.hasCustomColor,
  });

  final double size;
  final AppThemeTokens? overrideTokens;
  final AppThemeMode? overrideMode;
  final bool? hasCustomColor;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = overrideTokens ?? app.tokens;
    final mode = overrideMode ?? tokens.mode;
    final isCustom =
        hasCustomColor ?? app.customThemes[mode]?.isEmpty == false;

    final Color tileBg;
    final Color borderColor;
    final Color glyphTint;

    if (isCustom) {
      tileBg = tokens.accent;
      borderColor = tokens.accentBorder;
      glyphTint = tokens.accentInk;
    } else if (tokens.isDark) {
      tileBg = const Color(0xFF111319);
      borderColor = const Color(0x26FFFFFF);
      glyphTint = Colors.white;
    } else {
      tileBg = const Color(0xFF0A0A0A);
      borderColor = const Color(0x22404040);
      glyphTint = Colors.white;
    }

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.16),
      decoration: BoxDecoration(
        color: tileBg,
        borderRadius: BorderRadius.circular(size * 0.25),
        border: Border.all(color: borderColor, width: 1.0),
      ),
      child: Image.asset(
        'assets/images/samay-logo.png',
        fit: BoxFit.contain,
        color: glyphTint,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}
