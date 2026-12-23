import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/widgets/motion_primitives.dart';

/// Auth-scoped dark OLED palette & tokens extracted from Stitch project
/// "Samay Dark Mode Auth Screens" (`projects/17488705365464486605`).
///
/// Scoped strictly to `/login` and `/register` so the rest of Samay stays
/// on its global light-mode theme (`app_tokens.dart`).
abstract final class SamayAuthTokens {
  static const Color canvas = Color(0xFF000000);
  static const Color surface = Color(0xE00A0B0F); // #0A0B0F @ 88%
  static const Color surfaceSolid = Color(0xFF0A0B0F);
  static const Color surfaceContainer = Color(0xFF111319);
  static const Color sheetBorder = Color(0x14FFFFFF); // white @ 8%
  static const Color inputBorder = Color(0x1AFFFFFF); // white @ 10%
  static const Color inputBorderFocused = Color(0x73FFFFFF); // white @ 45%
  static const Color inputFocusSheen = Color(0x14FFFFFF); // white @ 8%

  static const Color inkPrimary = Color(0xFFFFFFFF);
  static const Color inkText = Color(0xFFF5F5F7);
  static const Color inkSecondary = Color(0xFFA1A1AA);
  static const Color inkMuted = Color(0xFF71717A);
  static const Color placeholder = Color(0xFF52525B);

  static const Color primary = Color(0xFFFFFFFF);
  static const Color primaryDisabled = Color(0x66FFFFFF);
  static const Color onPrimary = Color(0xFF000000);
  static const Color onPrimaryDisabled = Color(0x99000000);

  static const Color verified = Color(0xFF6EE7B7);
  static const Color verifiedBg = Color(0x146EE7B7); // 8%
  static const Color verifiedBorder = Color(0x386EE7B7); // 22%
  static const Color verifiedInputBorder = Color(0x406EE7B7); // 25%

  static const Color error = Color(0xFFF87171);
  static const Color errorBg = Color(0x14F87171); // 8%
  static const Color errorBorder = Color(0x40F87171); // 25%

  static const Color beamViolet = Color(0xFF9B8CFF);
  static const Color beamVioletMid = Color(0xFF5B4CE0);
  static const Color beamVioletDeep = Color(0xFF1E1548);
  static const Color beamBlue = Color(0xFF7AB8FF);
  static const Color beamBlueMid = Color(0xFF29528A);
  static const Color beamBlueDeep = Color(0xFF0D1B2F);

  static const double sheetTopRadius = 28.0;
  static const double inputRadius = 14.0;
  static const double cardRadius = 14.0;
  static const double pillRadius = 9999.0;

  static const double loginBeamHeight = 236.0;
  static const double registerBeamHeight = 144.0;

  static TextStyle headlineLg() => AppFontStyles.style(
    fontSize: 26,
    fontWeight: FontWeight.w500,
    color: inkPrimary,
    height: 32 / 26,
    letterSpacing: -0.78,
  );

  static TextStyle headlineMd() => AppFontStyles.style(
    fontSize: 24,
    fontWeight: FontWeight.w500,
    color: inkPrimary,
    height: 30 / 24,
    letterSpacing: -0.72,
  );

  static TextStyle bodyMd({Color color = inkPrimary}) => AppFontStyles.style(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: color,
    height: 20 / 14,
    letterSpacing: 0,
  );

  static TextStyle bodySm({Color color = inkSecondary}) => AppFontStyles.style(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: color,
    height: 18 / 13,
    letterSpacing: 0,
  );

  static TextStyle labelLg({Color color = onPrimary}) => AppFontStyles.style(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: color,
    height: 20 / 15,
    letterSpacing: -0.15,
  );

  static TextStyle labelMd({Color color = inkSecondary}) => AppFontStyles.style(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: color,
    height: 18 / 13,
    letterSpacing: 0,
  );

  static TextStyle labelSm({Color color = inkSecondary}) => AppFontStyles.style(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: color,
    height: 16 / 12,
    letterSpacing: 0,
  );

  static TextStyle monoMd({Color color = inkPrimary}) => AppFontStyles.style(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: color,
    height: 20 / 14,
    letterSpacing: 1.12,
    mono: true,
  );

  static TextStyle monoSm({Color color = inkPrimary}) => AppFontStyles.style(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: color,
    height: 16 / 12,
    letterSpacing: 0.48,
    mono: true,
  );
}

/// OLED auth layout shell with a volumetric curved light beam at the top and
/// a scrollable, bottom-anchored dark glass sheet (`28px` top radius,
/// `24px` backdrop blur, luminous top rim stroke).
class SamayAuthScaffold extends StatelessWidget {
  const SamayAuthScaffold({
    super.key,
    required this.beamHeight,
    required this.compactBeam,
    required this.topBar,
    required this.sheetTopPadding,
    required this.body,
    required this.footer,
    this.pinnedFooter,
    this.enableSheetBlur = true,
  });

  final double beamHeight;
  final bool compactBeam;
  final Widget topBar;
  final double sheetTopPadding;
  final Widget body;
  final Widget footer;

  /// Optional sticky bottom bar always visible above the gesture bar/keyboard
  /// (used on `/register` so `Continue`, `Next`, `Skip`, and `Create Account`
  /// are never pushed off-screen on compact phones or long option grids).
  final Widget? pinnedFooter;

  /// Disabling full-sheet `BackdropFilter` on heavy scrollable steps (such as
  /// the Step 3 avatar editor) avoids per-frame GPU blur re-rasterization.
  final bool enableSheetBlur;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomInset = media.viewPadding.bottom;
    final bottomPadding = bottomInset > 24 ? bottomInset : 24.0;
    final hasPinnedFooter = pinnedFooter != null;
    // Slight overlap lets the sheet's luminous top rim kiss the beam impact.
    const overlap = 20.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: SamayAuthTokens.surfaceSolid,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: SamayAuthTokens.canvas,
        resizeToAvoidBottomInset: true,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Builder(
              builder: (context) {
                final safeBeamTop = (beamHeight - overlap).clamp(64.0, 260.0);

                return Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, innerConstraints) {
                          final minSheetH =
                              (innerConstraints.maxHeight - safeBeamTop).clamp(
                                0.0,
                                double.infinity,
                              );
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              // Fixed top OLED stage with volumetric violet-white-blue beam.
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: beamHeight,
                                child: RepaintBoundary(
                                  child: SamayAuthBeamHeader(
                                    compact: compactBeam,
                                  ),
                                ),
                              ),
                              // Scrollable top bar + bottom-anchored glass sheet.
                              CustomScrollView(
                                physics: const ClampingScrollPhysics(),
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                slivers: [
                                  SliverToBoxAdapter(
                                    child: SizedBox(
                                      height: safeBeamTop,
                                      child: SafeArea(
                                        bottom: false,
                                        child: Align(
                                          alignment: Alignment.topCenter,
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              20,
                                              12,
                                              20,
                                              0,
                                            ),
                                            child: topBar,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  hasPinnedFooter
                                      ? SliverToBoxAdapter(
                                          child: ConstrainedBox(
                                            constraints: BoxConstraints(
                                              minHeight: minSheetH,
                                            ),
                                            child: SamayAuthGlassSheet(
                                              topPadding: sheetTopPadding,
                                              bottomPadding: 20,
                                              enableBlur: enableSheetBlur,
                                              body: body,
                                              footer: footer,
                                            ),
                                          ),
                                        )
                                      : SliverFillRemaining(
                                          hasScrollBody: false,
                                          child: SamayAuthGlassSheet(
                                            topPadding: sheetTopPadding,
                                            bottomPadding: bottomPadding,
                                            enableBlur: enableSheetBlur,
                                            body: body,
                                            footer: footer,
                                          ),
                                        ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    if (pinnedFooter != null)
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.fromLTRB(
                          20,
                          12,
                          20,
                          media.viewInsets.bottom > 0
                              ? 12
                              : (bottomInset > 12 ? bottomInset + 4 : 16),
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xF50A0B0F),
                          border: Border(
                            top: BorderSide(color: SamayAuthTokens.sheetBorder),
                          ),
                        ),
                        child: pinnedFooter,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Native Flutter recreation of Stitch's symmetric hyperbolic light-beam header
/// (violet left, sapphire right, white vertical core, elliptical impact bloom).
class SamayAuthBeamHeader extends StatelessWidget {
  const SamayAuthBeamHeader({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _VolumetricBeamPainter(compact: compact),
      child: const SizedBox.expand(),
    );
  }
}

class _VolumetricBeamPainter extends CustomPainter {
  const _VolumetricBeamPainter({required this.compact});

  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final sx = w / 390.0;
    final sy = compact ? (h / 144.0) : (h / 236.0);
    double px(double x) => x * sx;
    double py(double y) => y * sy;

    final blurLg = compact ? 14.0 : 16.0;
    final blurMd = compact ? 6.0 : 7.0;
    final blurSm = compact ? 2.0 : 2.5;

    final leftGradient = LinearGradient(
      begin: const Alignment(1.0, 0.0),
      end: const Alignment(-1.0, 0.7),
      colors: [
        Colors.white.withValues(alpha: 0.90),
        SamayAuthTokens.beamViolet.withValues(alpha: 0.72),
        SamayAuthTokens.beamVioletMid.withValues(alpha: 0.38),
        SamayAuthTokens.beamVioletDeep.withValues(alpha: 0.16),
        Colors.black.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.22, 0.52, 0.80, 1.0],
    );

    final rightGradient = LinearGradient(
      begin: const Alignment(-1.0, 0.0),
      end: const Alignment(1.0, 0.7),
      colors: [
        Colors.white.withValues(alpha: 0.90),
        SamayAuthTokens.beamBlue.withValues(alpha: 0.72),
        SamayAuthTokens.beamBlueMid.withValues(alpha: 0.38),
        SamayAuthTokens.beamBlueDeep.withValues(alpha: 0.16),
        Colors.black.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.22, 0.52, 0.80, 1.0],
    );

    final fullRect = Offset.zero & size;
    final leftRect = Rect.fromLTWH(0, 0, w / 2, h);
    final rightRect = Rect.fromLTWH(w / 2, 0, w / 2, h);

    // Wide atmospheric violet (left) & sapphire (right) hyperbolic flare.
    final wideLeft = Path()
      ..moveTo(px(195), 0)
      ..cubicTo(
        px(193),
        py(compact ? 58 : 96),
        px(178),
        py(compact ? 108 : 176),
        0,
        h,
      )
      ..lineTo(px(195), h)
      ..close();

    final wideRight = Path()
      ..moveTo(px(195), 0)
      ..cubicTo(
        px(197),
        py(compact ? 58 : 96),
        px(212),
        py(compact ? 108 : 176),
        w,
        h,
      )
      ..lineTo(px(195), h)
      ..close();

    canvas.drawPath(
      wideLeft,
      Paint()
        ..shader = leftGradient.createShader(leftRect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurLg),
    );
    canvas.drawPath(
      wideRight,
      Paint()
        ..shader = rightGradient.createShader(rightRect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurLg),
    );

    // Mid-density hyperbolic funnel.
    final midLeft = Path()
      ..moveTo(px(195), 0)
      ..cubicTo(
        px(194),
        py(compact ? 64 : 104),
        px(185),
        py(compact ? 114 : 186),
        px(compact ? 52 : 48),
        h,
      )
      ..lineTo(px(195), h)
      ..close();

    final midRight = Path()
      ..moveTo(px(195), 0)
      ..cubicTo(
        px(196),
        py(compact ? 64 : 104),
        px(205),
        py(compact ? 114 : 186),
        px(compact ? 338 : 342),
        h,
      )
      ..lineTo(px(195), h)
      ..close();

    canvas.drawPath(
      midLeft,
      Paint()
        ..shader = leftGradient.createShader(leftRect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurMd),
    );
    canvas.drawPath(
      midRight,
      Paint()
        ..shader = rightGradient.createShader(rightRect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurMd),
    );

    // Elliptical impact bloom resting on the top rim of the glass sheet.
    final bloomRx = px(compact ? 140 : 145);
    final bloomRy = py(compact ? 28 : 38);
    final bloomRect = Rect.fromCenter(
      center: Offset(w / 2, h),
      width: bloomRx * 2,
      height: bloomRy * 2,
    );
    final bloomGradient = RadialGradient(
      center: Alignment.center,
      radius: 0.55,
      colors: [
        Colors.white.withValues(alpha: compact ? 0.90 : 0.92),
        Colors.white.withValues(alpha: compact ? 0.30 : 0.32),
        SamayAuthTokens.beamViolet.withValues(alpha: 0.08),
        Colors.black.withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.28, 0.65, 1.0],
    );
    canvas.drawOval(
      bloomRect,
      Paint()
        ..shader = bloomGradient.createShader(bloomRect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurMd),
    );

    // Crisp central white vertical spine pinching and flaring at impact.
    final coreGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: compact ? 0.15 : 0.12),
        Colors.white.withValues(alpha: compact ? 0.68 : 0.65),
        Colors.white.withValues(alpha: 0.95),
        Colors.white,
      ],
      stops: compact
          ? const [0.0, 0.40, 0.85, 1.0]
          : const [0.0, 0.35, 0.82, 1.0],
    );

    final coreFlare = Path()
      ..moveTo(px(193.5), 0)
      ..cubicTo(
        px(194),
        py(compact ? 66 : 110),
        px(192),
        py(compact ? 116 : 190),
        px(compact ? 158 : 156),
        h,
      )
      ..lineTo(px(compact ? 232 : 234), h)
      ..cubicTo(
        px(198),
        py(compact ? 116 : 190),
        px(196),
        py(compact ? 66 : 110),
        px(196.5),
        0,
      )
      ..close();

    canvas.drawPath(
      coreFlare,
      Paint()
        ..shader = coreGradient.createShader(fullRect)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurSm),
    );

    canvas.drawRect(
      Rect.fromLTWH(px(194.25), 0, 1.5, h),
      Paint()
        ..shader = coreGradient.createShader(fullRect)
        ..color = Colors.white.withValues(alpha: 0.95),
    );
  }

  @override
  bool shouldRepaint(covariant _VolumetricBeamPainter oldDelegate) =>
      oldDelegate.compact != compact;
}

/// Bottom-anchored dark glass container with `28px` top corner radius,
/// `24px` backdrop blur, luminous top rim gradient stroke, and downward
/// ambient glow spill.
class SamayAuthGlassSheet extends StatelessWidget {
  const SamayAuthGlassSheet({
    super.key,
    required this.topPadding,
    required this.bottomPadding,
    required this.body,
    required this.footer,
    this.enableBlur = true,
  });

  final double topPadding;
  final double bottomPadding;
  final Widget body;
  final Widget footer;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    const topRadius = BorderRadius.vertical(
      top: Radius.circular(SamayAuthTokens.sheetTopRadius),
    );

    final inner = Container(
      decoration: BoxDecoration(
        color: enableBlur ? SamayAuthTokens.surface : const Color(0xF50A0B0F),
        borderRadius: topRadius,
        border: const Border(
          left: BorderSide(color: SamayAuthTokens.sheetBorder),
          right: BorderSide(color: SamayAuthTokens.sheetBorder),
          bottom: BorderSide(color: SamayAuthTokens.sheetBorder),
        ),
      ),
      child: Stack(
        children: [
          // 36px downward ambient light spill inside the top rim.
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 36,
            child: IgnorePointer(
              child: CustomPaint(painter: _InnerRimSpillPainter()),
            ),
          ),
          // 1px luminous gradient top rim stroke.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 1,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.transparent,
                      SamayAuthTokens.beamViolet.withValues(alpha: 0.85),
                      Colors.white,
                      SamayAuthTokens.beamBlue.withValues(alpha: 0.85),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.26, 0.50, 0.74, 1.0],
                  ),
                ),
              ),
            ),
          ),
          // Main content + footer.
          Padding(
            padding: EdgeInsets.fromLTRB(20, topPadding, 20, bottomPadding),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                body,
                Padding(padding: const EdgeInsets.only(top: 16), child: footer),
              ],
            ),
          ),
        ],
      ),
    );

    if (!enableBlur) {
      return ClipRRect(borderRadius: topRadius, child: inner);
    }

    return ClipRRect(
      borderRadius: topRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: inner,
      ),
    );
  }
}

class _InnerRimSpillPainter extends CustomPainter {
  const _InnerRimSpillPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    void drawEllipticalGlow(double cx, double rx, Color color, double alpha) {
      final rect = Rect.fromCenter(
        center: Offset(w * cx, 0),
        width: w * rx * 2,
        height: h * 2,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0.0),
            ],
          ).createShader(rect),
      );
    }

    drawEllipticalGlow(0.32, 0.52, SamayAuthTokens.beamViolet, 0.14);
    drawEllipticalGlow(0.68, 0.52, SamayAuthTokens.beamBlue, 0.14);
    drawEllipticalGlow(0.50, 0.36, Colors.white, 0.16);
  }

  @override
  bool shouldRepaint(covariant _InnerRimSpillPainter oldDelegate) => false;
}

/// Labeled dark input matching Stitch's `#111319` container, `14px` radius,
/// hairline border, focus sheen, and crisp `1.5px`-stroke icon feel.
class SamayAuthTextField extends StatefulWidget {
  const SamayAuthTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hintText,
    this.prefixIcon,
    this.suffix,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.mono = false,
    this.hasError = false,
    this.isVerified = false,
    this.enabled = true,
    this.autofillHints,
    this.onSubmitted,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String? hintText;
  final IconData? prefixIcon;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final bool mono;
  final bool hasError;
  final bool isVerified;
  final bool enabled;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<SamayAuthTextField> createState() => _SamayAuthTextFieldState();
}

class _SamayAuthTextFieldState extends State<SamayAuthTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted && _focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color fillColor;
    final Color borderColor;
    final Color iconColor;

    if (widget.hasError) {
      fillColor = SamayAuthTokens.errorBg;
      borderColor = SamayAuthTokens.errorBorder;
      iconColor = SamayAuthTokens.error;
    } else if (_focused) {
      fillColor = SamayAuthTokens.surfaceContainer;
      borderColor = SamayAuthTokens.inputBorderFocused;
      iconColor = SamayAuthTokens.inkText;
    } else if (widget.isVerified) {
      fillColor = SamayAuthTokens.surfaceContainer;
      borderColor = SamayAuthTokens.verifiedInputBorder;
      iconColor = SamayAuthTokens.inkSecondary;
    } else {
      fillColor = SamayAuthTokens.surfaceContainer;
      borderColor = SamayAuthTokens.inputBorder;
      iconColor = SamayAuthTokens.inkSecondary;
    }

    final textStyle = widget.mono
        ? SamayAuthTokens.monoMd(color: SamayAuthTokens.inkPrimary)
        : SamayAuthTokens.bodyMd(color: SamayAuthTokens.inkPrimary);
    final hintStyle = widget.mono
        ? SamayAuthTokens.bodyMd(color: SamayAuthTokens.placeholder)
        : SamayAuthTokens.bodyMd(color: SamayAuthTokens.placeholder);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.label.isNotEmpty) ...[
          Text(widget.label, style: SamayAuthTokens.labelMd()),
          const SizedBox(height: 6),
        ],
        AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(SamayAuthTokens.inputRadius),
            border: Border.all(color: borderColor),
          ),
          foregroundDecoration: _focused && !widget.hasError
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    SamayAuthTokens.inputRadius,
                  ),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      SamayAuthTokens.inputFocusSheen,
                      Colors.transparent,
                    ],
                    stops: [0.0, 0.06],
                  ),
                )
              : null,
          child: Row(
            children: [
              if (widget.prefixIcon != null) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 14, right: 10),
                  child: Icon(widget.prefixIcon, size: 16, color: iconColor),
                ),
              ] else
                const SizedBox(width: 14),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focusNode,
                  enabled: widget.enabled,
                  obscureText: widget.obscureText,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  textCapitalization: widget.textCapitalization,
                  autofillHints: widget.autofillHints,
                  onSubmitted: widget.onSubmitted,
                  onChanged: widget.onChanged,
                  cursorColor: SamayAuthTokens.inkPrimary,
                  style: textStyle,
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    hintStyle: hintStyle,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.only(
                      top: 14,
                      bottom: 14,
                      right: widget.suffix == null ? 14 : 4,
                    ),
                  ),
                ),
              ),
              ?widget.suffix,
            ],
          ),
        ),
      ],
    );
  }
}

/// High-contrast solid white pill primary button (`52px` min height).
class SamayAuthPrimaryButton extends StatelessWidget {
  const SamayAuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final active = enabled && !loading && onPressed != null;

    return MotionPressable(
      enabled: active,
      pressedScale: 0.985,
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: SamayAuthTokens.primary,
            foregroundColor: SamayAuthTokens.onPrimary,
            disabledBackgroundColor: SamayAuthTokens.primaryDisabled,
            disabledForegroundColor: SamayAuthTokens.onPrimaryDisabled,
            elevation: 0,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
          ),
          onPressed: active ? onPressed : null,
          child: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: SamayAuthTokens.onPrimary,
                  ),
                )
              : Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SamayAuthTokens.labelLg(
                    color: active
                        ? SamayAuthTokens.onPrimary
                        : SamayAuthTokens.onPrimaryDisabled,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Dark-theme feedback banner for errors (`#F87171`) and success (`#6EE7B7`).
class SamayAuthBanner extends StatelessWidget {
  const SamayAuthBanner({
    super.key,
    required this.text,
    this.isSuccess = false,
    this.trailing,
  });

  final String text;
  final bool isSuccess;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final fg = isSuccess ? SamayAuthTokens.verified : SamayAuthTokens.error;
    final bg = isSuccess ? SamayAuthTokens.verifiedBg : SamayAuthTokens.errorBg;
    final border = isSuccess
        ? SamayAuthTokens.verifiedBorder
        : SamayAuthTokens.errorBorder;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SamayAuthTokens.cardRadius),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  isSuccess ? LucideIcons.circleCheck : LucideIcons.circleAlert,
                  size: 15,
                  color: fg,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text, style: SamayAuthTokens.bodySm(color: fg)),
              ),
            ],
          ),
          if (trailing != null) ...[const SizedBox(height: 4), trailing!],
        ],
      ),
    );
  }
}

/// Circular dark glass icon button (used for back navigation on `/register`).
class SamayAuthCircleIconButton extends StatelessWidget {
  const SamayAuthCircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: MotionPressable(
        pressedScale: 0.94,
        child: Material(
          color: const Color(0xB30A0B0F),
          shape: const CircleBorder(
            side: BorderSide(color: SamayAuthTokens.inputBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon, size: 17, color: SamayAuthTokens.inkText),
            ),
          ),
        ),
      ),
    );
  }
}
