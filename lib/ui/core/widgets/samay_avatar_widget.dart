import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../domain/models/avatar_models.dart';

/// Optional zoom crop used in customizer mini-tiles so facial/outfit details are clear.
enum AvatarFocusRegion {
  full,
  face,
  beard,
  outfit,
}

class SamayAvatarWidget extends StatefulWidget {
  const SamayAvatarWidget({
    super.key,
    required this.config,
    this.size = 46,
    this.isCircle = false,
    this.borderRadius,
    this.borderColor,
    this.borderWidth = 1.2,
    this.showOnlineDot = false,
    this.isOnline = false,
    this.onlineDotBgColor,
    this.onlineDotActiveColor,
    this.onlineDotInactiveColor,
    this.showEditBadge = false,
    this.editBadgeBgColor,
    this.editBadgeIconColor,
    this.focusRegion = AvatarFocusRegion.full,
    this.interactive = false,
    this.onTap,
  });

  final AvatarConfig config;
  final double size;
  final bool isCircle;
  final double? borderRadius;
  final Color? borderColor;
  final double borderWidth;
  final bool showOnlineDot;
  final bool isOnline;
  final Color? onlineDotBgColor;
  final Color? onlineDotActiveColor;
  final Color? onlineDotInactiveColor;
  final bool showEditBadge;
  final Color? editBadgeBgColor;
  final Color? editBadgeIconColor;
  final AvatarFocusRegion focusRegion;
  final bool interactive;
  final VoidCallback? onTap;

  @override
  State<SamayAvatarWidget> createState() => _SamayAvatarWidgetState();
}

class _SamayAvatarWidgetState extends State<SamayAvatarWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceCtrl;
  bool _isWinkingTemp = false;

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  void _triggerReaction() {
    _bounceCtrl.forward(from: 0).then((_) {
      if (mounted) _bounceCtrl.reverse();
    });
    if (mounted) {
      setState(() => _isWinkingTemp = true);
      Future<void>.delayed(const Duration(milliseconds: 240), () {
        if (mounted) setState(() => _isWinkingTemp = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final radius = widget.isCircle ? size / 2 : (widget.borderRadius ?? size * 0.32);
    final dotSize = math.max(9.0, size * 0.24);
    final editSize = math.max(18.0, size * 0.34);

    final painterConfig = _isWinkingTemp
        ? widget.config.copyWith(eyeStyle: AvatarEyeStyle.wink)
        : widget.config;

    Widget avatarBody = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: widget.isCircle ? null : BorderRadius.circular(radius),
        border: Border.all(
          color: widget.borderColor ?? const Color(0x1F0F172A),
          width: widget.borderWidth,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          size: Size.square(size),
          painter: _SamayAvatarPainter(
            painterConfig,
            focusRegion: widget.focusRegion,
          ),
        ),
      ),
    );

    if (widget.interactive) {
      avatarBody = AnimatedBuilder(
        animation: _bounceCtrl,
        builder: (context, child) {
          final scale = 1.0 + math.sin(_bounceCtrl.value * math.pi) * 0.045;
          return Transform.scale(scale: scale, child: child);
        },
        child: avatarBody,
      );
    }

    final stacked = Stack(
      clipBehavior: Clip.none,
      children: [
        avatarBody,
        if (widget.showOnlineDot)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.isOnline
                    ? (widget.onlineDotActiveColor ?? const Color(0xFF16A34A))
                    : (widget.onlineDotInactiveColor ?? const Color(0xFF94A3B8)),
                border: Border.all(
                  color: widget.onlineDotBgColor ?? Colors.white,
                  width: size >= 52 ? 2.4 : 1.8,
                ),
              ),
            ),
          ),
        if (widget.showEditBadge)
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              width: editSize,
              height: editSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.editBadgeBgColor ?? const Color(0xFF0070F3),
                border: Border.all(
                  color: widget.onlineDotBgColor ?? Colors.white,
                  width: 2,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x26000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Icon(
                LucideIcons.pencil,
                size: editSize * 0.5,
                color: widget.editBadgeIconColor ?? Colors.white,
              ),
            ),
          ),
      ],
    );

    if (widget.onTap == null && !widget.interactive) return stacked;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.interactive) _triggerReaction();
        widget.onTap?.call();
      },
      child: stacked,
    );
  }
}

/// Renders an [AvatarConfig] off-screen into PNG bytes for sharing or rich notifications.
class SamayAvatarExporter {
  SamayAvatarExporter._();

  static Future<Uint8List?> toPngBytes(
    AvatarConfig config, {
    double size = 256,
    bool isCircle = false,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final rect = Offset.zero & Size.square(size);
    if (isCircle) {
      canvas.clipPath(Path()..addOval(rect));
    } else {
      canvas.clipRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(size * 0.28)),
      );
    }
    _SamayAvatarPainter(config).paint(canvas, Size.square(size));
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.round(), size.round());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }
}

class _SamayAvatarPainter extends CustomPainter {
  const _SamayAvatarPainter(
    this.config, {
    this.focusRegion = AvatarFocusRegion.full,
  });

  final AvatarConfig config;
  final AvatarFocusRegion focusRegion;

  Color _darken(Color c, double amount) =>
      Color.lerp(c, Colors.black, amount) ?? c;

  Color _lighten(Color c, double amount) =>
      Color.lerp(c, Colors.white, amount) ?? c;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final isMicro = s <= 36;
    final isHighDetail = s >= 90;
    final strokeBoost = isMicro ? 1.18 : 1.0;

    final bgColor = parseAvatarHex(config.bgColor, const Color(0xFFE8F1FE));
    final bgSecondary = config.bgSecondaryColor.isNotEmpty
        ? parseAvatarHex(config.bgSecondaryColor, _darken(bgColor, 0.12))
        : (bgColor.computeLuminance() < 0.25
            ? _lighten(bgColor, 0.16)
            : _darken(bgColor, 0.08));

    // 1. Backdrop & Pattern Layer (unzoomed so focus tiles keep clean frame)
    _paintBackdrop(canvas, size, s, bgColor, bgSecondary);

    canvas.save();
    if (focusRegion == AvatarFocusRegion.face) {
      canvas.translate(size.width * 0.5, size.height * 0.44);
      canvas.scale(1.42);
      canvas.translate(-size.width * 0.5, -size.height * 0.44);
    } else if (focusRegion == AvatarFocusRegion.beard) {
      canvas.translate(size.width * 0.5, size.height * 0.56);
      canvas.scale(1.45);
      canvas.translate(-size.width * 0.5, -size.height * 0.56);
    } else if (focusRegion == AvatarFocusRegion.outfit) {
      canvas.translate(size.width * 0.5, size.height * 0.78);
      canvas.scale(1.36);
      canvas.translate(-size.width * 0.5, -size.height * 0.78);
    }

    final cx = size.width * 0.5;
    final skin = parseAvatarHex(config.skinColor, const Color(0xFFE0A882));
    final skinShadow = _darken(skin, 0.15);
    final cheekTint = Color.lerp(skin, const Color(0xFFE11D48), 0.22) ?? skin;
    final hair = parseAvatarHex(config.hairColor, const Color(0xFF1A1D24));
    final hairHighlight = config.hairHighlightColor.isNotEmpty
        ? parseAvatarHex(config.hairHighlightColor, _lighten(hair, 0.28))
        : _lighten(hair, 0.2);
    final hairShadow = _darken(hair, 0.22);
    final facialHairColor = config.facialHairColor.isNotEmpty
        ? parseAvatarHex(config.facialHairColor, hairShadow)
        : _darken(hair, 0.12);
    final shirt = parseAvatarHex(config.shirtColor, const Color(0xFF0070F3));
    final shirtShadow = _darken(shirt, 0.2);
    final shirtHighlight = _lighten(shirt, 0.14);
    final shirtAccent = config.shirtAccentColor.isNotEmpty
        ? parseAvatarHex(config.shirtAccentColor, const Color(0xFFF8FAFC))
        : (shirt.computeLuminance() > 0.55
            ? _darken(shirt, 0.35)
            : const Color(0xFFF8FAFC));
    final eyeIris = parseAvatarHex(config.eyeColor, const Color(0xFF1E293B));
    final eyewearColor =
        parseAvatarHex(config.eyewearColor, const Color(0xFF1E293B));
    final headwearColor = config.headwearColor.isNotEmpty
        ? parseAvatarHex(config.headwearColor, shirt)
        : shirt;

    final isMale = config.gender == AvatarGender.male;
    final isFemale = config.gender == AvatarGender.female;

    final headRadiusX = s *
        switch (config.faceShape) {
          AvatarFaceShape.round => isMale ? 0.242 : 0.232,
          AvatarFaceShape.square => isMale ? 0.242 : 0.228,
          AvatarFaceShape.heart => 0.226,
          AvatarFaceShape.balanced =>
            isMale ? 0.235 : (isFemale ? 0.215 : 0.225),
        };
    final headRadiusY = s *
        switch (config.faceShape) {
          AvatarFaceShape.round => 0.236,
          AvatarFaceShape.square => 0.252,
          AvatarFaceShape.heart => 0.252,
          AvatarFaceShape.balanced => isMale ? 0.255 : 0.248,
        };
    final headCy = s * 0.445;
    final shoulderTopY = s * 0.728;

    // 2. Back Hair & Hoodie Back Volume Layer
    _paintBackHair(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      headRadiusY,
      hair,
      hairShadow,
      shirt,
      shirtShadow,
      shirtAccent,
    );

    // 3. Tapered Neck & Shirt / Outfit Layer
    _paintShirtAndNeck(
      canvas,
      size,
      s,
      cx,
      headCy,
      headRadiusY,
      shoulderTopY,
      isFemale: isFemale,
      isMale: isMale,
      skin: skin,
      skinShadow: skinShadow,
      shirt: shirt,
      shirtShadow: shirtShadow,
      shirtHighlight: shirtHighlight,
      shirtAccent: shirtAccent,
    );

    // 4. Ears & Ear-Mounted Jewelry (skipped if Hijab/Turban covers ears)
    if (!config.hairStyle.coversTopAndEars) {
      _paintEarsAndJewelry(
        canvas,
        s,
        cx,
        headCy,
        headRadiusX,
        skin: skin,
        skinShadow: skinShadow,
        accent: shirtAccent,
      );
    }

    // 5. Head / Jaw Silhouette
    _paintHeadShape(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      headRadiusY,
      skin: skin,
      skinShadow: skinShadow,
      isMale: isMale,
      isHighDetail: isHighDetail,
    );

    // 6. Cheek Details (Blush / Freckles / Dimples / Beauty Mark)
    _paintCheekDetails(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      cheekTint: cheekTint,
      skinShadow: skinShadow,
      isFemale: isFemale,
      isMicro: isMicro,
    );

    // 7. Facial Hair Layer (drawn under mouth/nose contour)
    _paintFacialHair(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      headRadiusY,
      facialHairColor: facialHairColor,
      isMicro: isMicro,
    );

    // 8. Facial Features (Eyes with Sclera + Iris, Brows, Nose, Mouth)
    _paintFaceFeatures(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      hairShadow: hairShadow,
      skinShadow: skinShadow,
      eyeIris: eyeIris,
      cheekTint: cheekTint,
      isMale: isMale,
      isFemale: isFemale,
      isHighDetail: isHighDetail,
      strokeBoost: strokeBoost,
    );

    // 9. Front Hair / Hijab / Turban Layer (smartly tucks under caps/hats)
    _paintFrontHair(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      headRadiusY,
      hair: hair,
      hairHighlight: hairHighlight,
      hairShadow: hairShadow,
      shirtAccent: shirtAccent,
      isHighDetail: isHighDetail,
    );

    // 10. Eyewear Layer
    _paintEyewear(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      eyewearColor: eyewearColor,
      strokeBoost: strokeBoost,
    );

    // 11. Top Headwear & Over-Ear Headphones
    _paintHeadwearAndHeadphones(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      headRadiusY,
      headwearColor: headwearColor,
      shirt: shirt,
      shirtAccent: shirtAccent,
    );

    canvas.restore();
  }

  void _paintBackdrop(
    Canvas canvas,
    Size size,
    double s,
    Color bgColor,
    Color bgSecondary,
  ) {
    final fullRect = Offset.zero & size;
    switch (config.bgStyle) {
      case AvatarBgStyle.softGlow:
        canvas.drawRect(fullRect, Paint()..color = bgColor);
        final glowPaint = Paint()
          ..shader = RadialGradient(
            center: const Alignment(0, -0.25),
            radius: 0.9,
            colors: [
              Colors.white.withValues(alpha: 0.45),
              bgColor.withValues(alpha: 0.0),
            ],
          ).createShader(fullRect);
        canvas.drawRect(fullRect, glowPaint);

      case AvatarBgStyle.radialDual:
        canvas.drawRect(
          fullRect,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(0.1, -0.35),
              radius: 1.05,
              colors: [bgSecondary, bgColor],
            ).createShader(fullRect),
        );

      case AvatarBgStyle.diagonalSplit:
        canvas.drawRect(fullRect, Paint()..color = bgColor);
        final split = Path()
          ..moveTo(0, size.height * 0.72)
          ..lineTo(size.width, size.height * 0.25)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
        canvas.drawPath(split, Paint()..color = bgSecondary.withValues(alpha: 0.65));

      case AvatarBgStyle.polkaDots:
        canvas.drawRect(fullRect, Paint()..color = bgColor);
        final dotPaint = Paint()..color = bgSecondary.withValues(alpha: 0.52);
        const cols = 4;
        for (var r = 0; r < cols; r++) {
          for (var c = 0; c < cols; c++) {
            final offset = (r.isOdd ? 0.12 : 0.0) * size.width;
            final x = (c + 0.35) * (size.width / cols) + offset;
            final y = (r + 0.35) * (size.height / cols);
            canvas.drawCircle(Offset(x, y), s * 0.036, dotPaint);
          }
        }

      case AvatarBgStyle.campusGrid:
        canvas.drawRect(fullRect, Paint()..color = bgColor);
        final gridPaint = Paint()
          ..color = bgSecondary.withValues(alpha: 0.42)
          ..strokeWidth = math.max(1.0, s * 0.008);
        final step = size.width / 5;
        for (var i = 1; i < 5; i++) {
          canvas.drawLine(
            Offset(step * i, 0),
            Offset(step * i, size.height),
            gridPaint,
          );
          canvas.drawLine(
            Offset(0, step * i),
            Offset(size.width, step * i),
            gridPaint,
          );
        }
    }
  }

  void _paintBackHair(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx,
    double ry,
    Color hair,
    Color hairShadow,
    Color shirt,
    Color shirtShadow,
    Color shirtAccent,
  ) {
    final backPaint = Paint()..color = hairShadow;
    final mainPaint = Paint()..color = hair;

    // Hoodie back collar volume
    if (config.shirtStyle == AvatarShirtStyle.hoodie) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, s * 0.72),
            width: rx * 1.65,
            height: s * 0.16,
          ),
          Radius.circular(s * 0.08),
        ),
        Paint()..color = shirtShadow,
      );
    }

    switch (config.hairStyle) {
      case AvatarHairStyle.longStraight:
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTRB(
            cx - rx * 1.24,
            headCy - ry * 0.45,
            cx + rx * 1.24,
            s * 0.96,
          ),
          topLeft: Radius.circular(rx * 1.1),
          topRight: Radius.circular(rx * 1.1),
          bottomLeft: Radius.circular(s * 0.12),
          bottomRight: Radius.circular(s * 0.12),
        );
        canvas.drawRRect(rect, backPaint);

      case AvatarHairStyle.wavyShoulder:
      case AvatarHairStyle.messyWaves:
        final bottomY = config.hairStyle == AvatarHairStyle.wavyShoulder
            ? s * 0.89
            : headCy + ry * 1.02;
        final widthBoost =
            config.hairStyle == AvatarHairStyle.wavyShoulder ? 1.48 : 1.28;
        final path = Path()
          ..moveTo(cx - rx * 1.12, headCy - ry * 0.35)
          ..quadraticBezierTo(
            cx - rx * widthBoost,
            headCy + ry * 0.45,
            cx - rx * 1.22,
            bottomY,
          )
          ..quadraticBezierTo(cx, bottomY + s * 0.05, cx + rx * 1.22, bottomY)
          ..quadraticBezierTo(
            cx + rx * widthBoost,
            headCy + ry * 0.45,
            cx + rx * 1.12,
            headCy - ry * 0.35,
          )
          ..close();
        canvas.drawPath(path, backPaint);

      case AvatarHairStyle.bob:
        final path = Path()
          ..moveTo(cx - rx * 1.18, headCy - ry * 0.35)
          ..quadraticBezierTo(
            cx - rx * 1.38,
            headCy + ry * 0.55,
            cx - rx * 1.05,
            headCy + ry * 1.18,
          )
          ..lineTo(cx + rx * 1.05, headCy + ry * 1.18)
          ..quadraticBezierTo(
            cx + rx * 1.38,
            headCy + ry * 0.55,
            cx + rx * 1.18,
            headCy - ry * 0.35,
          )
          ..close();
        canvas.drawPath(path, backPaint);

      case AvatarHairStyle.ponytail:
        final tail = Path()
          ..moveTo(cx + rx * 0.55, headCy - ry * 0.55)
          ..quadraticBezierTo(
            cx + rx * 1.65,
            headCy - ry * 0.25,
            cx + rx * 1.45,
            headCy + ry * 1.25,
          )
          ..quadraticBezierTo(
            cx + rx * 1.08,
            headCy + ry * 1.08,
            cx + rx * 0.92,
            headCy + ry * 0.35,
          )
          ..close();
        canvas.drawPath(tail, backPaint);
        canvas.drawCircle(
          Offset(cx + rx * 0.85, headCy - ry * 0.48),
          s * 0.036,
          Paint()..color = shirtAccent,
        );

      case AvatarHairStyle.twintails:
        for (final dir in [-1.0, 1.0]) {
          final tail = Path()
            ..moveTo(cx + dir * rx * 0.92, headCy - ry * 0.25)
            ..quadraticBezierTo(
              cx + dir * rx * 1.55,
              headCy + ry * 0.2,
              cx + dir * rx * 1.36,
              s * 0.88,
            )
            ..quadraticBezierTo(
              cx + dir * rx * 1.02,
              s * 0.82,
              cx + dir * rx * 0.95,
              headCy + ry * 0.45,
            )
            ..close();
          canvas.drawPath(tail, backPaint);
          canvas.drawCircle(
            Offset(cx + dir * rx * 1.02, headCy - ry * 0.28),
            s * 0.035,
            Paint()..color = shirtAccent,
          );
        }

      case AvatarHairStyle.braids:
        for (final dir in [-1.0, 1.0]) {
          for (var i = 0; i < 6; i++) {
            final bx = cx + dir * (rx * (1.08 - i * 0.02));
            final by = headCy + ry * 0.12 + i * s * 0.072;
            canvas.drawOval(
              Rect.fromCenter(
                center: Offset(bx, by),
                width: s * 0.078,
                height: s * 0.09,
              ),
              i.isEven ? mainPaint : backPaint,
            );
          }
          canvas.drawCircle(
            Offset(cx + dir * rx * 0.98, headCy + ry * 0.12 + 5.6 * s * 0.072),
            s * 0.024,
            Paint()..color = shirtAccent,
          );
        }

      case AvatarHairStyle.bun:
        if (config.headwear == AvatarHeadwear.none) {
          canvas.drawCircle(
            Offset(cx, headCy - ry * 1.12),
            s * 0.115,
            mainPaint,
          );
          canvas.drawCircle(
            Offset(cx, headCy - ry * 1.14),
            s * 0.082,
            backPaint,
          );
        }

      case AvatarHairStyle.curly:
        for (var i = 0; i < 7; i++) {
          final angle = math.pi + (i / 6) * math.pi;
          final px = cx + math.cos(angle) * rx * 1.08;
          final py = headCy - ry * 0.12 + math.sin(angle) * ry * 1.02;
          canvas.drawCircle(Offset(px, py), s * 0.085, mainPaint);
        }

      case AvatarHairStyle.afro:
        canvas.drawCircle(
          Offset(cx, headCy - ry * 0.3),
          rx * 1.56,
          mainPaint,
        );
        for (var i = 0; i < 10; i++) {
          final angle = math.pi * 0.85 + (i / 9) * math.pi * 1.3;
          final px = cx + math.cos(angle) * rx * 1.42;
          final py = headCy - ry * 0.25 + math.sin(angle) * ry * 1.28;
          canvas.drawCircle(Offset(px, py), s * 0.095, backPaint);
        }

      case AvatarHairStyle.hijab:
        final drape = Path()
          ..moveTo(cx - rx * 1.24, headCy - ry * 0.18)
          ..cubicTo(
            cx - rx * 1.32,
            headCy - ry * 1.28,
            cx + rx * 1.32,
            headCy - ry * 1.28,
            cx + rx * 1.24,
            headCy - ry * 0.18,
          )
          ..quadraticBezierTo(
            cx + rx * 1.38,
            s * 0.72,
            cx + rx * 1.45,
            s * 0.96,
          )
          ..lineTo(cx - rx * 1.45, s * 0.96)
          ..quadraticBezierTo(
            cx - rx * 1.38,
            s * 0.72,
            cx - rx * 1.24,
            headCy - ry * 0.18,
          )
          ..close();
        canvas.drawPath(drape, backPaint);

      case AvatarHairStyle.shortCrop:
      case AvatarHairStyle.spiky:
      case AvatarHairStyle.sidePart:
      case AvatarHairStyle.curtainBangs:
      case AvatarHairStyle.undercutFade:
      case AvatarHairStyle.buzz:
      case AvatarHairStyle.turban:
        break;
    }
  }

  void _paintShirtAndNeck(
    Canvas canvas,
    Size size,
    double s,
    double cx,
    double headCy,
    double headRadiusY,
    double shoulderTopY, {
    required bool isFemale,
    required bool isMale,
    required Color skin,
    required Color skinShadow,
    required Color shirt,
    required Color shirtShadow,
    required Color shirtHighlight,
    required Color shirtAccent,
  }) {
    final neckW = s * (isMale ? 0.162 : 0.142);
    final neckTop = headCy + headRadiusY * 0.72;
    final neckPath = Path()
      ..moveTo(cx - neckW * 0.48, neckTop)
      ..lineTo(cx + neckW * 0.48, neckTop)
      ..quadraticBezierTo(
        cx + neckW * 0.5,
        shoulderTopY - s * 0.02,
        cx + neckW * 0.62,
        shoulderTopY + s * 0.07,
      )
      ..lineTo(cx - neckW * 0.62, shoulderTopY + s * 0.07)
      ..quadraticBezierTo(
        cx - neckW * 0.5,
        shoulderTopY - s * 0.02,
        cx - neckW * 0.48,
        neckTop,
      )
      ..close();
    canvas.drawPath(neckPath, Paint()..color = skin);

    // Soft curved chin cast shadow on neck
    final chinShadowPath = Path()
      ..moveTo(cx - neckW * 0.5, neckTop)
      ..lineTo(cx + neckW * 0.5, neckTop)
      ..lineTo(cx + neckW * 0.52, neckTop + s * 0.055)
      ..quadraticBezierTo(
        cx,
        neckTop + s * 0.085,
        cx - neckW * 0.52,
        neckTop + s * 0.055,
      )
      ..close();
    canvas.drawPath(
      chinShadowPath,
      Paint()..color = skinShadow.withValues(alpha: 0.45),
    );

    final shoulderHalf = s * (isMale ? 0.375 : (isFemale ? 0.335 : 0.355));
    final bodyPath = Path()
      ..moveTo(cx - neckW * 0.66, shoulderTopY)
      ..quadraticBezierTo(
        cx - shoulderHalf * 0.72,
        shoulderTopY + s * 0.018,
        cx - shoulderHalf,
        size.height,
      )
      ..lineTo(cx + shoulderHalf, size.height)
      ..quadraticBezierTo(
        cx + shoulderHalf * 0.72,
        shoulderTopY + s * 0.018,
        cx + neckW * 0.66,
        shoulderTopY,
      )
      ..close();

    canvas.drawPath(bodyPath, Paint()..color = shirt);

    // Subtle chest highlight
    final shinePath = Path()
      ..moveTo(cx - shoulderHalf * 0.52, size.height)
      ..quadraticBezierTo(
        cx,
        shoulderTopY + s * 0.12,
        cx + shoulderHalf * 0.52,
        size.height,
      )
      ..close();
    canvas.drawPath(
      shinePath,
      Paint()..color = shirtHighlight.withValues(alpha: 0.14),
    );

    switch (config.shirtStyle) {
      case AvatarShirtStyle.crewTee:
        final collarPath = Path()
          ..moveTo(cx - neckW * 0.68, shoulderTopY)
          ..quadraticBezierTo(
            cx,
            shoulderTopY + s * 0.095,
            cx + neckW * 0.68,
            shoulderTopY,
          );
        canvas.drawPath(collarPath, Paint()..color = skin);
        canvas.drawPath(
          collarPath,
          Paint()
            ..color = config.shirtAccentColor.isNotEmpty ? shirtAccent : shirtShadow
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.026
            ..strokeCap = StrokeCap.round,
        );

      case AvatarShirtStyle.vNeck:
        final vPath = Path()
          ..moveTo(cx - neckW * 0.66, shoulderTopY)
          ..lineTo(cx, shoulderTopY + s * 0.118)
          ..lineTo(cx + neckW * 0.66, shoulderTopY)
          ..close();
        canvas.drawPath(vPath, Paint()..color = skin);
        canvas.drawPath(
          vPath,
          Paint()
            ..color = config.shirtAccentColor.isNotEmpty ? shirtAccent : shirtShadow
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.022
            ..strokeJoin = StrokeJoin.round,
        );

      case AvatarShirtStyle.collarPolo:
        final openV = Path()
          ..moveTo(cx - neckW * 0.52, shoulderTopY)
          ..lineTo(cx, shoulderTopY + s * 0.09)
          ..lineTo(cx + neckW * 0.52, shoulderTopY)
          ..close();
        canvas.drawPath(openV, Paint()..color = skin);
        final lapelColor =
            config.shirtAccentColor.isNotEmpty ? shirtAccent : shirtShadow;
        for (final dir in [-1.0, 1.0]) {
          final lapel = Path()
            ..moveTo(cx + dir * neckW * 0.65, shoulderTopY)
            ..lineTo(cx + dir * s * 0.015, shoulderTopY + s * 0.095)
            ..lineTo(cx + dir * neckW * 0.85, shoulderTopY + s * 0.075)
            ..close();
          canvas.drawPath(lapel, Paint()..color = lapelColor);
        }
        canvas.drawLine(
          Offset(cx, shoulderTopY + s * 0.09),
          Offset(cx, shoulderTopY + s * 0.175),
          Paint()
            ..color = shirtShadow
            ..strokeWidth = s * 0.016,
        );

      case AvatarShirtStyle.hoodie:
        final hoodRim = Path()
          ..moveTo(cx - neckW * 0.92, shoulderTopY + s * 0.015)
          ..quadraticBezierTo(
            cx,
            shoulderTopY + s * 0.115,
            cx + neckW * 0.92,
            shoulderTopY + s * 0.015,
          );
        canvas.drawPath(
          hoodRim,
          Paint()
            ..color = shirtShadow
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.05
            ..strokeCap = StrokeCap.round,
        );
        final stringPaint = Paint()
          ..color = shirtAccent
          ..strokeWidth = s * 0.018
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(cx - s * 0.05, shoulderTopY + s * 0.078),
          Offset(cx - s * 0.05, shoulderTopY + s * 0.2),
          stringPaint,
        );
        canvas.drawLine(
          Offset(cx + s * 0.05, shoulderTopY + s * 0.078),
          Offset(cx + s * 0.05, shoulderTopY + s * 0.185),
          stringPaint,
        );

      case AvatarShirtStyle.varsityJacket:
        // Contrast raglan sleeves
        for (final dir in [-1.0, 1.0]) {
          final sleeve = Path()
            ..moveTo(cx + dir * shoulderHalf * 0.56, shoulderTopY + s * 0.016)
            ..quadraticBezierTo(
              cx + dir * shoulderHalf * 0.82,
              shoulderTopY + s * 0.03,
              cx + dir * shoulderHalf,
              size.height,
            )
            ..lineTo(cx + dir * shoulderHalf * 0.54, size.height)
            ..close();
          canvas.drawPath(sleeve, Paint()..color = shirtAccent);
        }
        // Ribbed collar & center snap placket
        final ribCollar = Path()
          ..moveTo(cx - neckW * 0.72, shoulderTopY)
          ..quadraticBezierTo(
            cx,
            shoulderTopY + s * 0.088,
            cx + neckW * 0.72,
            shoulderTopY,
          );
        canvas.drawPath(ribCollar, Paint()..color = skin);
        canvas.drawPath(
          ribCollar,
          Paint()
            ..color = shirtAccent
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.028
            ..strokeCap = StrokeCap.round,
        );
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(cx, shoulderTopY + s * (0.115 + i * 0.052)),
            s * 0.011,
            Paint()..color = shirtAccent,
          );
        }

      case AvatarShirtStyle.sweater:
        final knitCollar = Path()
          ..moveTo(cx - neckW * 0.75, shoulderTopY - s * 0.005)
          ..quadraticBezierTo(
            cx,
            shoulderTopY + s * 0.085,
            cx + neckW * 0.75,
            shoulderTopY - s * 0.005,
          );
        canvas.drawPath(knitCollar, Paint()..color = skin);
        canvas.drawPath(
          knitCollar,
          Paint()
            ..color = shirtAccent
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.036
            ..strokeCap = StrokeCap.round,
        );
        // Subtle knit stripe across chest
        canvas.drawLine(
          Offset(cx - shoulderHalf * 0.72, shoulderTopY + s * 0.155),
          Offset(cx + shoulderHalf * 0.72, shoulderTopY + s * 0.155),
          Paint()
            ..color = shirtAccent.withValues(alpha: 0.7)
            ..strokeWidth = s * 0.026,
        );

      case AvatarShirtStyle.blazerTie:
        // Crisp white inner dress shirt + accent tie + blazer lapels
        final shirtV = Path()
          ..moveTo(cx - neckW * 0.58, shoulderTopY)
          ..lineTo(cx, shoulderTopY + s * 0.24)
          ..lineTo(cx + neckW * 0.58, shoulderTopY)
          ..close();
        canvas.drawPath(shirtV, Paint()..color = const Color(0xFFF8FAFC));
        final tiePath = Path()
          ..moveTo(cx - s * 0.022, shoulderTopY + s * 0.02)
          ..lineTo(cx + s * 0.022, shoulderTopY + s * 0.02)
          ..lineTo(cx + s * 0.028, shoulderTopY + s * 0.19)
          ..lineTo(cx, shoulderTopY + s * 0.24)
          ..lineTo(cx - s * 0.028, shoulderTopY + s * 0.19)
          ..close();
        canvas.drawPath(tiePath, Paint()..color = shirtAccent);
        for (final dir in [-1.0, 1.0]) {
          final lapel = Path()
            ..moveTo(cx + dir * neckW * 0.62, shoulderTopY)
            ..lineTo(cx + dir * neckW * 1.02, shoulderTopY + s * 0.09)
            ..lineTo(cx + dir * s * 0.02, shoulderTopY + s * 0.22)
            ..close();
          canvas.drawPath(lapel, Paint()..color = shirtShadow);
        }

      case AvatarShirtStyle.kurta:
        // Mandarin collar + vertical placket
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, shoulderTopY + s * 0.01),
              width: neckW * 1.25,
              height: s * 0.048,
            ),
            Radius.circular(s * 0.015),
          ),
          Paint()..color = shirtShadow,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              cx - s * 0.02,
              shoulderTopY + s * 0.025,
              s * 0.04,
              s * 0.18,
            ),
            Radius.circular(s * 0.012),
          ),
          Paint()..color = shirtAccent,
        );
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(cx, shoulderTopY + s * (0.065 + i * 0.045)),
            s * 0.008,
            Paint()..color = shirtShadow,
          );
        }
    }

    // Soft hijab front collar fold over shoulders
    if (config.hairStyle == AvatarHairStyle.hijab) {
      final drapeFront = Path()
        ..moveTo(cx - neckW * 1.15, shoulderTopY - s * 0.01)
        ..quadraticBezierTo(
          cx,
          shoulderTopY + s * 0.145,
          cx + neckW * 1.15,
          shoulderTopY - s * 0.01,
        )
        ..quadraticBezierTo(
          cx + neckW * 1.05,
          shoulderTopY + s * 0.075,
          cx,
          shoulderTopY + s * 0.175,
        )
        ..quadraticBezierTo(
          cx - neckW * 1.05,
          shoulderTopY + s * 0.075,
          cx - neckW * 1.15,
          shoulderTopY - s * 0.01,
        )
        ..close();
      canvas.drawPath(
        drapeFront,
        Paint()..color = parseAvatarHex(config.hairColor, const Color(0xFF1A1D24)),
      );
    }
  }

  void _paintEarsAndJewelry(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double headRadiusX, {
    required Color skin,
    required Color skinShadow,
    required Color accent,
  }) {
    final earPaint = Paint()..color = skin;
    final earInnerPaint = Paint()..color = skinShadow.withValues(alpha: 0.55);
    final earY = headCy + s * 0.028;
    final earW = s * 0.048;
    final earH = s * 0.078;

    for (final dir in [-1.0, 1.0]) {
      final ex = cx + dir * (headRadiusX * 0.96);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(ex, earY), width: earW, height: earH),
        earPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(ex - dir * s * 0.005, earY + s * 0.004),
          width: earW * 0.48,
          height: earH * 0.52,
        ),
        earInnerPaint,
      );

      switch (config.earwear) {
        case AvatarEarwear.studEarrings:
          canvas.drawCircle(
            Offset(ex + dir * s * 0.006, earY + earH * 0.42),
            s * 0.013,
            Paint()..color = accent,
          );
        case AvatarEarwear.goldHoops:
          canvas.drawCircle(
            Offset(ex + dir * s * 0.008, earY + earH * 0.56),
            s * 0.024,
            Paint()
              ..color = const Color(0xFFF59E0B)
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.009,
          );
        case AvatarEarwear.earbuds:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(ex - dir * s * 0.002, earY + s * 0.026),
                width: s * 0.018,
                height: s * 0.058,
              ),
              Radius.circular(s * 0.008),
            ),
            Paint()..color = const Color(0xFFF8FAFC),
          );
        case AvatarEarwear.none:
        case AvatarEarwear.headphones:
          break;
      }
    }
  }

  void _paintHeadShape(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx,
    double ry, {
    required Color skin,
    required Color skinShadow,
    required bool isMale,
    required bool isHighDetail,
  }) {
    final headPath = Path();
    switch (config.faceShape) {
      case AvatarFaceShape.square:
        headPath.moveTo(cx - rx, headCy - ry * 0.18);
        headPath.cubicTo(
          cx - rx,
          headCy - ry * 1.02,
          cx + rx,
          headCy - ry * 1.02,
          cx + rx,
          headCy - ry * 0.18,
        );
        headPath.cubicTo(
          cx + rx * 1.02,
          headCy + ry * 0.72,
          cx + rx * 0.72,
          headCy + ry,
          cx,
          headCy + ry,
        );
        headPath.cubicTo(
          cx - rx * 0.72,
          headCy + ry,
          cx - rx * 1.02,
          headCy + ry * 0.72,
          cx - rx,
          headCy - ry * 0.18,
        );

      case AvatarFaceShape.round:
        headPath.addOval(
          Rect.fromCenter(
            center: Offset(cx, headCy),
            width: rx * 2.02,
            height: ry * 1.96,
          ),
        );

      case AvatarFaceShape.heart:
        headPath.moveTo(cx - rx * 1.02, headCy - ry * 0.16);
        headPath.cubicTo(
          cx - rx * 1.02,
          headCy - ry * 1.02,
          cx + rx * 1.02,
          headCy - ry * 1.02,
          cx + rx * 1.02,
          headCy - ry * 0.16,
        );
        headPath.cubicTo(
          cx + rx * 0.96,
          headCy + ry * 0.56,
          cx + rx * 0.42,
          headCy + ry * 0.98,
          cx,
          headCy + ry,
        );
        headPath.cubicTo(
          cx - rx * 0.42,
          headCy + ry * 0.98,
          cx - rx * 0.96,
          headCy + ry * 0.56,
          cx - rx * 1.02,
          headCy - ry * 0.16,
        );

      case AvatarFaceShape.balanced:
        final jawFactor = isMale ? 0.62 : 0.52;
        headPath.moveTo(cx - rx, headCy - ry * 0.14);
        headPath.cubicTo(
          cx - rx,
          headCy - ry * 1.02,
          cx + rx,
          headCy - ry * 1.02,
          cx + rx,
          headCy - ry * 0.14,
        );
        headPath.cubicTo(
          cx + rx,
          headCy + ry * 0.6,
          cx + rx * jawFactor,
          headCy + ry * 0.99,
          cx,
          headCy + ry * 0.99,
        );
        headPath.cubicTo(
          cx - rx * jawFactor,
          headCy + ry * 0.99,
          cx - rx,
          headCy + ry * 0.6,
          cx - rx,
          headCy - ry * 0.14,
        );
    }
    headPath.close();
    canvas.drawPath(headPath, Paint()..color = skin);

    if (isHighDetail) {
      // Soft chin ambient occlusion rim
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx, headCy + ry * 0.1),
          width: rx * 1.72,
          height: ry * 1.75,
        ),
        math.pi * 0.25,
        math.pi * 0.5,
        false,
        Paint()
          ..color = skinShadow.withValues(alpha: 0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.015,
      );
    }
  }

  void _paintCheekDetails(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx, {
    required Color cheekTint,
    required Color skinShadow,
    required bool isFemale,
    required bool isMicro,
  }) {
    if (config.cheekDetail == AvatarCheekDetail.none) return;

    if (config.cheekDetail == AvatarCheekDetail.softBlush) {
      final blushPaint = Paint()
        ..color = cheekTint.withValues(alpha: isFemale ? 0.34 : 0.18);
      for (final dir in [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx + dir * rx * 0.54, headCy + s * 0.056),
            width: s * 0.075,
            height: s * 0.042,
          ),
          blushPaint,
        );
      }
    } else if (config.cheekDetail == AvatarCheekDetail.freckles && !isMicro) {
      final frecklePaint = Paint()
        ..color = _darken(skinShadow, 0.18).withValues(alpha: 0.65);
      for (final dir in [-1.0, 1.0]) {
        final bx = cx + dir * rx * 0.52;
        final by = headCy + s * 0.048;
        canvas.drawCircle(Offset(bx - s * 0.02, by), s * 0.0055, frecklePaint);
        canvas.drawCircle(Offset(bx, by + s * 0.01), s * 0.006, frecklePaint);
        canvas.drawCircle(
          Offset(bx + s * 0.018, by - s * 0.004),
          s * 0.005,
          frecklePaint,
        );
      }
    } else if (config.cheekDetail == AvatarCheekDetail.dimples) {
      final dimplePaint = Paint()
        ..color = skinShadow.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.01
        ..strokeCap = StrokeCap.round;
      for (final dir in [-1.0, 1.0]) {
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx + dir * rx * 0.44, headCy + s * 0.112),
            width: s * 0.028,
            height: s * 0.032,
          ),
          dir < 0 ? math.pi * 0.72 : -math.pi * 0.22,
          math.pi * 0.5,
          false,
          dimplePaint,
        );
      }
    } else if (config.cheekDetail == AvatarCheekDetail.beautyMark) {
      canvas.drawCircle(
        Offset(cx + rx * 0.42, headCy + s * 0.068),
        s * 0.0085,
        Paint()..color = const Color(0xFF3B261D),
      );
    }
  }

  void _paintFacialHair(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx,
    double ry, {
    required Color facialHairColor,
    required bool isMicro,
  }) {
    if (config.facialHair == AvatarFacialHair.none) return;
    final beardPaint = Paint()..color = facialHairColor;

    switch (config.facialHair) {
      case AvatarFacialHair.none:
        break;

      case AvatarFacialHair.stubble:
        canvas.drawPath(
          Path()
            ..moveTo(cx - rx * 0.92, headCy + ry * 0.16)
            ..cubicTo(
              cx - rx * 0.88,
              headCy + ry * 0.85,
              cx - rx * 0.4,
              headCy + ry * 1.0,
              cx,
              headCy + ry * 1.0,
            )
            ..cubicTo(
              cx + rx * 0.4,
              headCy + ry * 1.0,
              cx + rx * 0.88,
              headCy + ry * 0.85,
              cx + rx * 0.92,
              headCy + ry * 0.16,
            )
            ..quadraticBezierTo(
              cx,
              headCy + ry * 0.58,
              cx - rx * 0.92,
              headCy + ry * 0.16,
            )
            ..close(),
          Paint()..color = facialHairColor.withValues(alpha: 0.24),
        );
        if (!isMicro) {
          final dotPaint = Paint()
            ..color = facialHairColor.withValues(alpha: 0.45);
          for (var i = -3; i <= 3; i++) {
            canvas.drawCircle(
              Offset(cx + i * s * 0.032, headCy + ry * 0.82),
              s * 0.0045,
              dotPaint,
            );
          }
        }

      case AvatarFacialHair.mustache:
        final stache = Path()
          ..moveTo(cx - s * 0.085, headCy + s * 0.095)
          ..quadraticBezierTo(
            cx - s * 0.038,
            headCy + s * 0.068,
            cx,
            headCy + s * 0.085,
          )
          ..quadraticBezierTo(
            cx + s * 0.038,
            headCy + s * 0.068,
            cx + s * 0.085,
            headCy + s * 0.095,
          )
          ..quadraticBezierTo(
            cx,
            headCy + s * 0.096,
            cx - s * 0.085,
            headCy + s * 0.095,
          )
          ..close();
        canvas.drawPath(stache, beardPaint);

      case AvatarFacialHair.goatee:
        final goatee = Path()
          ..moveTo(cx - rx * 0.34, headCy + ry * 0.62)
          ..quadraticBezierTo(
            cx,
            headCy + ry * 0.72,
            cx + rx * 0.34,
            headCy + ry * 0.62,
          )
          ..quadraticBezierTo(
            cx + rx * 0.28,
            headCy + ry * 1.06,
            cx,
            headCy + ry * 1.08,
          )
          ..quadraticBezierTo(
            cx - rx * 0.28,
            headCy + ry * 1.06,
            cx - rx * 0.34,
            headCy + ry * 0.62,
          )
          ..close();
        canvas.drawPath(goatee, beardPaint);

      case AvatarFacialHair.boxedBeard:
        final boxed = Path()
          ..moveTo(cx - rx * 0.96, headCy + ry * 0.14)
          ..cubicTo(
            cx - rx * 0.96,
            headCy + ry * 0.86,
            cx - rx * 0.45,
            headCy + ry * 1.03,
            cx,
            headCy + ry * 1.03,
          )
          ..cubicTo(
            cx + rx * 0.45,
            headCy + ry * 1.03,
            cx + rx * 0.96,
            headCy + ry * 0.86,
            cx + rx * 0.96,
            headCy + ry * 0.14,
          )
          ..quadraticBezierTo(
            cx + rx * 0.62,
            headCy + ry * 0.45,
            cx,
            headCy + ry * 0.32,
          )
          ..quadraticBezierTo(
            cx - rx * 0.62,
            headCy + ry * 0.45,
            cx - rx * 0.96,
            headCy + ry * 0.14,
          )
          ..close();
        canvas.drawPath(boxed, beardPaint);

      case AvatarFacialHair.fullBeard:
        final full = Path()
          ..moveTo(cx - rx * 0.98, headCy + ry * 0.08)
          ..cubicTo(
            cx - rx * 1.04,
            headCy + ry * 0.98,
            cx - rx * 0.48,
            headCy + ry * 1.24,
            cx,
            headCy + ry * 1.24,
          )
          ..cubicTo(
            cx + rx * 0.48,
            headCy + ry * 1.24,
            cx + rx * 1.04,
            headCy + ry * 0.98,
            cx + rx * 0.98,
            headCy + ry * 0.08,
          )
          ..quadraticBezierTo(
            cx + rx * 0.56,
            headCy + ry * 0.44,
            cx,
            headCy + ry * 0.28,
          )
          ..quadraticBezierTo(
            cx - rx * 0.56,
            headCy + ry * 0.44,
            cx - rx * 0.98,
            headCy + ry * 0.08,
          )
          ..close();
        canvas.drawPath(full, beardPaint);
    }
  }

  void _paintFaceFeatures(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx, {
    required Color hairShadow,
    required Color skinShadow,
    required Color eyeIris,
    required Color cheekTint,
    required bool isMale,
    required bool isFemale,
    required bool isHighDetail,
    required double strokeBoost,
  }) {
    final eyeY = headCy + s * 0.005;
    final eyeOffsetX = rx * 0.42;

    // 1. Eyebrows
    final browWeight = switch (config.eyebrowStyle) {
      AvatarEyebrowStyle.thick => 0.025,
      AvatarEyebrowStyle.arched => 0.015,
      AvatarEyebrowStyle.natural => isMale ? 0.021 : 0.016,
      AvatarEyebrowStyle.straight => 0.019,
      AvatarEyebrowStyle.playfulRaised => 0.018,
    };
    final browPaint = Paint()
      ..color = hairShadow.withValues(alpha: 0.88)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * browWeight * strokeBoost;
    final browBaseY = eyeY - s * 0.056;
    for (final dir in [-1.0, 1.0]) {
      final bx = cx + dir * eyeOffsetX;
      final lift =
          (config.eyebrowStyle == AvatarEyebrowStyle.playfulRaised && dir > 0)
              ? -s * 0.015
              : 0.0;
      final by = browBaseY + lift;
      final p = Path();
      switch (config.eyebrowStyle) {
        case AvatarEyebrowStyle.straight:
          p.moveTo(bx - s * 0.042, by);
          p.lineTo(bx + s * 0.042, by);
        case AvatarEyebrowStyle.arched:
          p.moveTo(bx - s * 0.044, by + s * 0.008);
          p.quadraticBezierTo(bx, by - s * 0.022, bx + s * 0.044, by + s * 0.008);
        case AvatarEyebrowStyle.natural:
        case AvatarEyebrowStyle.thick:
        case AvatarEyebrowStyle.playfulRaised:
          p.moveTo(bx - s * 0.042, by + s * 0.005);
          p.quadraticBezierTo(bx, by - s * 0.012, bx + s * 0.042, by + s * 0.004);
      }
      canvas.drawPath(p, browPaint);
    }

    // 2. Eyes (Sclera + Colored Iris + Pupil + Specular Highlight)
    void drawOpenEye(double ex, bool isLeft, {bool focused = false, bool bright = false}) {
      final eyeW = s * 0.068;
      final eyeH = focused ? s * 0.046 : (bright ? s * 0.064 : s * 0.056);
      // Soft sclera almond
      canvas.drawOval(
        Rect.fromCenter(center: Offset(ex, eyeY), width: eyeW, height: eyeH),
        Paint()..color = Colors.white,
      );
      // Iris circle
      final irisR = bright ? s * 0.024 : s * 0.021;
      canvas.drawCircle(Offset(ex, eyeY), irisR, Paint()..color = eyeIris);
      // Pupil
      canvas.drawCircle(
        Offset(ex, eyeY),
        irisR * 0.54,
        Paint()..color = const Color(0xFF0F172A),
      );
      // Specular highlight
      canvas.drawCircle(
        Offset(ex - irisR * 0.38, eyeY - irisR * 0.38),
        irisR * 0.34,
        Paint()..color = Colors.white,
      );
      if (bright && isHighDetail) {
        canvas.drawCircle(
          Offset(ex + irisR * 0.35, eyeY + irisR * 0.35),
          irisR * 0.16,
          Paint()..color = Colors.white.withValues(alpha: 0.85),
        );
      }
      // Upper lash line
      canvas.drawArc(
        Rect.fromCenter(center: Offset(ex, eyeY), width: eyeW * 1.05, height: eyeH),
        math.pi * 1.06,
        math.pi * 0.88,
        false,
        Paint()
          ..color = const Color(0xFF0F172A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * (isFemale ? 0.013 : 0.01) * strokeBoost
          ..strokeCap = StrokeCap.round,
      );
      if (isFemale) {
        final dir = isLeft ? -1.0 : 1.0;
        canvas.drawLine(
          Offset(ex + dir * eyeW * 0.44, eyeY - s * 0.01),
          Offset(ex + dir * (eyeW * 0.44 + s * 0.015), eyeY - s * 0.022),
          Paint()
            ..color = const Color(0xFF0F172A)
            ..strokeWidth = s * 0.01 * strokeBoost
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    void drawHappyEye(double ex) {
      canvas.drawPath(
        Path()
          ..moveTo(ex - s * 0.032, eyeY + s * 0.006)
          ..quadraticBezierTo(
            ex,
            eyeY - s * 0.028,
            ex + s * 0.032,
            eyeY + s * 0.006,
          ),
        Paint()
          ..color = const Color(0xFF0F172A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.018 * strokeBoost
          ..strokeCap = StrokeCap.round,
      );
    }

    switch (config.eyeStyle) {
      case AvatarEyeStyle.classic:
        drawOpenEye(cx - eyeOffsetX, true);
        drawOpenEye(cx + eyeOffsetX, false);
      case AvatarEyeStyle.focused:
        drawOpenEye(cx - eyeOffsetX, true, focused: true);
        drawOpenEye(cx + eyeOffsetX, false, focused: true);
      case AvatarEyeStyle.sparkle:
        drawOpenEye(cx - eyeOffsetX, true, bright: true);
        drawOpenEye(cx + eyeOffsetX, false, bright: true);
      case AvatarEyeStyle.happy:
        drawHappyEye(cx - eyeOffsetX);
        drawHappyEye(cx + eyeOffsetX);
      case AvatarEyeStyle.relaxed:
        for (final ex in [cx - eyeOffsetX, cx + eyeOffsetX]) {
          canvas.drawArc(
            Rect.fromCenter(
              center: Offset(ex, eyeY - s * 0.004),
              width: s * 0.06,
              height: s * 0.024,
            ),
            0.12,
            math.pi - 0.24,
            false,
            Paint()
              ..color = const Color(0xFF0F172A)
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.017 * strokeBoost
              ..strokeCap = StrokeCap.round,
          );
        }
      case AvatarEyeStyle.wink:
        drawOpenEye(cx - eyeOffsetX, true);
        drawHappyEye(cx + eyeOffsetX);
    }

    // 3. Nose
    final nosePaint = Paint()
      ..color = skinShadow.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.013 * strokeBoost
      ..strokeCap = StrokeCap.round;
    switch (config.noseStyle) {
      case AvatarNoseStyle.softCurve:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.012, headCy + s * 0.056)
            ..quadraticBezierTo(
              cx,
              headCy + s * 0.072,
              cx + s * 0.014,
              headCy + s * 0.056,
            ),
          nosePaint,
        );
      case AvatarNoseStyle.button:
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx, headCy + s * 0.055),
            width: s * 0.028,
            height: s * 0.022,
          ),
          0.2,
          math.pi - 0.4,
          false,
          nosePaint,
        );
      case AvatarNoseStyle.straight:
        canvas.drawPath(
          Path()
            ..moveTo(cx + s * 0.004, headCy + s * 0.018)
            ..lineTo(cx - s * 0.006, headCy + s * 0.062)
            ..lineTo(cx + s * 0.012, headCy + s * 0.065),
          nosePaint,
        );
      case AvatarNoseStyle.wide:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.022, headCy + s * 0.056)
            ..quadraticBezierTo(
              cx,
              headCy + s * 0.075,
              cx + s * 0.022,
              headCy + s * 0.056,
            ),
          nosePaint,
        );
    }

    // 4. Mouth
    final mouthY = headCy + s * 0.116;
    final lipColor = config.facialHair == AvatarFacialHair.fullBeard ||
            config.facialHair == AvatarFacialHair.boxedBeard
        ? const Color(0xFF9F1239)
        : const Color(0xFF7C2D12);
    final mouthPaint = Paint()
      ..color = lipColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.017 * strokeBoost
      ..strokeCap = StrokeCap.round;

    switch (config.mouthStyle) {
      case AvatarMouthStyle.smile:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.05, mouthY - s * 0.007)
            ..quadraticBezierTo(
              cx,
              mouthY + s * 0.036,
              cx + s * 0.05,
              mouthY - s * 0.007,
            ),
          mouthPaint,
        );
      case AvatarMouthStyle.grin:
        final grinPath = Path()
          ..moveTo(cx - s * 0.058, mouthY - s * 0.01)
          ..quadraticBezierTo(
            cx,
            mouthY + s * 0.054,
            cx + s * 0.058,
            mouthY - s * 0.01,
          )
          ..close();
        canvas.drawPath(grinPath, Paint()..color = Colors.white);
        canvas.drawPath(grinPath, mouthPaint);
      case AvatarMouthStyle.laugh:
        final laughPath = Path()
          ..moveTo(cx - s * 0.062, mouthY - s * 0.012)
          ..quadraticBezierTo(
            cx,
            mouthY + s * 0.066,
            cx + s * 0.062,
            mouthY - s * 0.012,
          )
          ..close();
        canvas.drawPath(laughPath, Paint()..color = const Color(0xFF881337));
        // Tongue + top teeth strip
        canvas.save();
        canvas.clipPath(laughPath);
        canvas.drawRect(
          Rect.fromLTWH(cx - s * 0.065, mouthY - s * 0.014, s * 0.13, s * 0.02),
          Paint()..color = Colors.white,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx, mouthY + s * 0.035),
            width: s * 0.068,
            height: s * 0.032,
          ),
          Paint()..color = cheekTint,
        );
        canvas.restore();
        canvas.drawPath(laughPath, mouthPaint);
      case AvatarMouthStyle.calm:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.038, mouthY + s * 0.004)
            ..quadraticBezierTo(
              cx,
              mouthY + s * 0.014,
              cx + s * 0.038,
              mouthY + s * 0.004,
            ),
          mouthPaint,
        );
      case AvatarMouthStyle.smirk:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.04, mouthY + s * 0.006)
            ..quadraticBezierTo(
              cx + s * 0.025,
              mouthY + s * 0.024,
              cx + s * 0.055,
              mouthY - s * 0.012,
            ),
          mouthPaint,
        );
      case AvatarMouthStyle.catSmile:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.045, mouthY - s * 0.002)
            ..quadraticBezierTo(
              cx - s * 0.022,
              mouthY + s * 0.024,
              cx,
              mouthY + s * 0.004,
            )
            ..quadraticBezierTo(
              cx + s * 0.022,
              mouthY + s * 0.024,
              cx + s * 0.045,
              mouthY - s * 0.002,
            ),
          mouthPaint,
        );
      case AvatarMouthStyle.whistle:
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(cx, mouthY + s * 0.008),
            width: s * 0.03,
            height: s * 0.026,
          ),
          Paint()..color = const Color(0xFF881337),
        );
    }
  }

  void _paintFrontHair(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx,
    double ry, {
    required Color hair,
    required Color hairHighlight,
    required Color hairShadow,
    required Color shirtAccent,
    required bool isHighDetail,
  }) {
    final mainPaint = Paint()..color = hair;
    final hasHat = config.headwear != AvatarHeadwear.none &&
        config.headwear != AvatarHeadwear.headband &&
        !config.hairStyle.coversTopAndEars;

    // When wearing a cap/beanie/gradCap, tuck crown height down while preserving sideburns & bangs!
    final crownScale = hasHat ? 0.62 : 1.0;

    switch (config.hairStyle) {
      case AvatarHairStyle.hijab:
        final wrap = Path()
          ..moveTo(cx - rx * 1.15, headCy + ry * 0.25)
          ..cubicTo(
            cx - rx * 1.2,
            headCy - ry * 1.24,
            cx + rx * 1.2,
            headCy - ry * 1.24,
            cx + rx * 1.15,
            headCy + ry * 0.25,
          )
          ..quadraticBezierTo(
            cx + rx * 0.96,
            headCy - ry * 0.65,
            cx,
            headCy - ry * 0.62,
          )
          ..quadraticBezierTo(
            cx - rx * 0.96,
            headCy - ry * 0.65,
            cx - rx * 1.15,
            headCy + ry * 0.25,
          )
          ..close();
        canvas.drawPath(wrap, mainPaint);

      case AvatarHairStyle.turban:
        final wrap = Path()
          ..moveTo(cx - rx * 1.12, headCy - ry * 0.16)
          ..cubicTo(
            cx - rx * 1.26,
            headCy - ry * 1.38,
            cx + rx * 1.26,
            headCy - ry * 1.38,
            cx + rx * 1.12,
            headCy - ry * 0.16,
          )
          ..quadraticBezierTo(
            cx + rx * 0.5,
            headCy - ry * 0.62,
            cx,
            headCy - ry * 0.44,
          )
          ..quadraticBezierTo(
            cx - rx * 0.5,
            headCy - ry * 0.62,
            cx - rx * 1.12,
            headCy - ry * 0.16,
          )
          ..close();
        canvas.drawPath(wrap, mainPaint);
        // Overlapping fold lines
        final foldPaint = Paint()
          ..color = hairShadow
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.015;
        canvas.drawLine(
          Offset(cx - rx * 0.9, headCy - ry * 0.48),
          Offset(cx + rx * 0.42, headCy - ry * 1.05),
          foldPaint,
        );
        canvas.drawLine(
          Offset(cx + rx * 0.9, headCy - ry * 0.48),
          Offset(cx - rx * 0.42, headCy - ry * 1.05),
          foldPaint,
        );
        canvas.drawCircle(
          Offset(cx, headCy - ry * 0.72),
          s * 0.016,
          Paint()..color = shirtAccent,
        );

      case AvatarHairStyle.shortCrop:
        final path = Path()
          ..moveTo(cx - rx * 1.02, headCy - ry * 0.14)
          ..cubicTo(
            cx - rx * 1.06,
            headCy - ry * 1.16 * crownScale,
            cx + rx * 1.06,
            headCy - ry * 1.16 * crownScale,
            cx + rx * 1.02,
            headCy - ry * 0.14,
          )
          ..quadraticBezierTo(
            cx + rx * 0.55,
            headCy - ry * 0.54,
            cx,
            headCy - ry * 0.52,
          )
          ..quadraticBezierTo(
            cx - rx * 0.55,
            headCy - ry * 0.54,
            cx - rx * 1.02,
            headCy - ry * 0.14,
          )
          ..close();
        canvas.drawPath(path, mainPaint);

      case AvatarHairStyle.buzz:
        final path = Path()
          ..moveTo(cx - rx * 0.98, headCy - ry * 0.25)
          ..cubicTo(
            cx - rx * 0.98,
            headCy - ry * 1.05 * crownScale,
            cx + rx * 0.98,
            headCy - ry * 1.05 * crownScale,
            cx + rx * 0.98,
            headCy - ry * 0.25,
          )
          ..quadraticBezierTo(
            cx,
            headCy - ry * 0.62,
            cx - rx * 0.98,
            headCy - ry * 0.25,
          )
          ..close();
        canvas.drawPath(path, Paint()..color = hair.withValues(alpha: 0.92));

      case AvatarHairStyle.undercutFade:
        // Tapered shaved fade sides + voluminous top pompadour
        final sideFade = Paint()..color = hair.withValues(alpha: 0.42);
        for (final dir in [-1.0, 1.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                cx + dir * rx * 0.88 - (dir < 0 ? s * 0.025 : 0),
                headCy - ry * 0.35,
                s * 0.032,
                s * 0.08,
              ),
              Radius.circular(s * 0.016),
            ),
            sideFade,
          );
        }
        final top = Path()
          ..moveTo(cx - rx * 0.88, headCy - ry * 0.32)
          ..cubicTo(
            cx - rx * 0.92,
            headCy - ry * 1.24 * crownScale,
            cx + rx * 1.05,
            headCy - ry * 1.3 * crownScale,
            cx + rx * 0.9,
            headCy - ry * 0.32,
          )
          ..quadraticBezierTo(
            cx + rx * 0.25,
            headCy - ry * 0.64,
            cx - rx * 0.88,
            headCy - ry * 0.32,
          )
          ..close();
        canvas.drawPath(top, mainPaint);

      case AvatarHairStyle.spiky:
        if (hasHat) {
          // Under hat: draw tidy fringe peeking under brim
          canvas.drawPath(
            Path()
              ..moveTo(cx - rx * 0.96, headCy - ry * 0.18)
              ..lineTo(cx - rx * 0.55, headCy - ry * 0.48)
              ..lineTo(cx, headCy - ry * 0.36)
              ..lineTo(cx + rx * 0.55, headCy - ry * 0.48)
              ..lineTo(cx + rx * 0.96, headCy - ry * 0.18)
              ..close(),
            mainPaint,
          );
        } else {
          final path = Path()
            ..moveTo(cx - rx * 1.0, headCy - ry * 0.12)
            ..lineTo(cx - rx * 1.08, headCy - ry * 0.72)
            ..lineTo(cx - rx * 0.62, headCy - ry * 0.92)
            ..lineTo(cx - rx * 0.35, headCy - ry * 1.24)
            ..lineTo(cx, headCy - ry * 0.96)
            ..lineTo(cx + rx * 0.35, headCy - ry * 1.26)
            ..lineTo(cx + rx * 0.7, headCy - ry * 0.92)
            ..lineTo(cx + rx * 1.08, headCy - ry * 0.72)
            ..lineTo(cx + rx * 1.0, headCy - ry * 0.12)
            ..quadraticBezierTo(
              cx + rx * 0.4,
              headCy - ry * 0.56,
              cx,
              headCy - ry * 0.44,
            )
            ..quadraticBezierTo(
              cx - rx * 0.4,
              headCy - ry * 0.56,
              cx - rx * 1.0,
              headCy - ry * 0.12,
            )
            ..close();
          canvas.drawPath(path, mainPaint);
        }

      case AvatarHairStyle.sidePart:
        final path = Path()
          ..moveTo(cx - rx * 1.03, headCy - ry * 0.12)
          ..cubicTo(
            cx - rx * 1.08,
            headCy - ry * 1.18 * crownScale,
            cx + rx * 1.1,
            headCy - ry * 1.22 * crownScale,
            cx + rx * 1.02,
            headCy - ry * 0.12,
          )
          ..quadraticBezierTo(
            cx + rx * 0.6,
            headCy - ry * 0.56,
            cx - rx * 0.15,
            headCy - ry * 0.5,
          )
          ..quadraticBezierTo(
            cx - rx * 0.72,
            headCy - ry * 0.34,
            cx - rx * 1.03,
            headCy - ry * 0.12,
          )
          ..close();
        canvas.drawPath(path, mainPaint);

      case AvatarHairStyle.curtainBangs:
        final baseCrown = Path()
          ..moveTo(cx - rx * 1.04, headCy - ry * 0.1)
          ..cubicTo(
            cx - rx * 1.08,
            headCy - ry * 1.15 * crownScale,
            cx + rx * 1.08,
            headCy - ry * 1.15 * crownScale,
            cx + rx * 1.04,
            headCy - ry * 0.1,
          )
          ..lineTo(cx + rx * 0.15, headCy - ry * 0.48)
          ..lineTo(cx - rx * 0.15, headCy - ry * 0.48)
          ..close();
        canvas.drawPath(baseCrown, mainPaint);
        // Sweeping left and right curtain locks framing forehead
        for (final dir in [-1.0, 1.0]) {
          final curtain = Path()
            ..moveTo(cx, headCy - ry * 0.65)
            ..quadraticBezierTo(
              cx + dir * rx * 0.48,
              headCy - ry * 0.2,
              cx + dir * rx * 0.98,
              headCy + ry * 0.02,
            )
            ..quadraticBezierTo(
              cx + dir * rx * 0.92,
              headCy - ry * 0.52,
              cx,
              headCy - ry * 0.72,
            )
            ..close();
          canvas.drawPath(curtain, mainPaint);
        }

      case AvatarHairStyle.curly:
      case AvatarHairStyle.afro:
        final curlSize =
            config.hairStyle == AvatarHairStyle.afro ? s * 0.095 : s * 0.088;
        final archLift = hasHat ? 0.48 : 0.72;
        for (var i = 0; i < 6; i++) {
          final t = i / 5.0;
          final x = cx - rx * 0.85 + t * (rx * 1.7);
          final y =
              headCy - ry * (archLift + math.sin(t * math.pi) * 0.25 * crownScale);
          canvas.drawCircle(Offset(x, y), curlSize, mainPaint);
        }

      case AvatarHairStyle.messyWaves:
      case AvatarHairStyle.longStraight:
      case AvatarHairStyle.wavyShoulder:
      case AvatarHairStyle.bob:
      case AvatarHairStyle.braids:
        final path = Path()
          ..moveTo(cx - rx * 1.06, headCy - ry * 0.08)
          ..cubicTo(
            cx - rx * 1.06,
            headCy - ry * 1.14 * crownScale,
            cx + rx * 1.06,
            headCy - ry * 1.14 * crownScale,
            cx + rx * 1.06,
            headCy - ry * 0.08,
          )
          ..quadraticBezierTo(
            cx + rx * 0.52,
            headCy - ry * 0.65,
            cx + rx * 0.06,
            headCy - ry * 0.48,
          )
          ..quadraticBezierTo(
            cx - rx * 0.55,
            headCy - ry * 0.65,
            cx - rx * 1.06,
            headCy - ry * 0.08,
          )
          ..close();
        canvas.drawPath(path, mainPaint);

      case AvatarHairStyle.ponytail:
      case AvatarHairStyle.twintails:
      case AvatarHairStyle.bun:
        final path = Path()
          ..moveTo(cx - rx * 1.02, headCy - ry * 0.14)
          ..cubicTo(
            cx - rx * 1.02,
            headCy - ry * 1.1 * crownScale,
            cx + rx * 1.02,
            headCy - ry * 1.1 * crownScale,
            cx + rx * 1.02,
            headCy - ry * 0.14,
          )
          ..quadraticBezierTo(
            cx,
            headCy - ry * 0.68,
            cx - rx * 1.02,
            headCy - ry * 0.14,
          )
          ..close();
        canvas.drawPath(path, mainPaint);
    }

    // Optional hair highlight streaks / crown sheen
    if (!hasHat && config.hairStyle != AvatarHairStyle.buzz) {
      final hasCustomHighlight = config.hairHighlightColor.isNotEmpty;
      final sheenPaint = Paint()
        ..color = hairHighlight.withValues(alpha: hasCustomHighlight ? 0.85 : 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * (hasCustomHighlight ? 0.024 : 0.018)
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(
        Path()
          ..moveTo(cx - rx * 0.45, headCy - ry * 0.88)
          ..quadraticBezierTo(
            cx,
            headCy - ry * 0.98,
            cx + rx * 0.42,
            headCy - ry * 0.84,
          ),
        sheenPaint,
      );
      if (hasCustomHighlight && isHighDetail) {
        canvas.drawPath(
          Path()
            ..moveTo(cx - rx * 0.72, headCy - ry * 0.48)
            ..quadraticBezierTo(
              cx - rx * 0.88,
              headCy - ry * 0.25,
              cx - rx * 0.94,
              headCy - ry * 0.05,
            ),
          sheenPaint,
        );
      }
    }
  }

  void _paintEyewear(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx, {
    required Color eyewearColor,
    required double strokeBoost,
  }) {
    if (config.eyewear == AvatarEyewear.none) return;
    final eyeY = headCy + s * 0.005;
    final eyeOffsetX = rx * 0.42;

    switch (config.eyewear) {
      case AvatarEyewear.none:
        break;

      case AvatarEyewear.rectGlasses:
        final framePaint = Paint()
          ..color = eyewearColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.017 * strokeBoost;
        final glassFill = Paint()..color = const Color(0x22FFFFFF);
        final lensW = s * 0.148;
        final lensH = s * 0.098;
        for (final dir in [-1.0, 1.0]) {
          final rr = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx + dir * eyeOffsetX, eyeY),
              width: lensW,
              height: lensH,
            ),
            Radius.circular(s * 0.025),
          );
          canvas.drawRRect(rr, glassFill);
          canvas.drawRRect(rr, framePaint);
        }
        canvas.drawLine(
          Offset(cx - eyeOffsetX + lensW / 2, eyeY),
          Offset(cx + eyeOffsetX - lensW / 2, eyeY),
          framePaint,
        );

      case AvatarEyewear.roundGlasses:
        final framePaint = Paint()
          ..color = eyewearColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.016 * strokeBoost;
        final r = s * 0.066;
        canvas.drawCircle(
          Offset(cx - eyeOffsetX, eyeY),
          r,
          Paint()..color = const Color(0x18FFFFFF),
        );
        canvas.drawCircle(
          Offset(cx + eyeOffsetX, eyeY),
          r,
          Paint()..color = const Color(0x18FFFFFF),
        );
        canvas.drawCircle(Offset(cx - eyeOffsetX, eyeY), r, framePaint);
        canvas.drawCircle(Offset(cx + eyeOffsetX, eyeY), r, framePaint);
        canvas.drawLine(
          Offset(cx - eyeOffsetX + r, eyeY),
          Offset(cx + eyeOffsetX - r, eyeY),
          framePaint,
        );

      case AvatarEyewear.catEyeGlasses:
        final framePaint = Paint()
          ..color = eyewearColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.017 * strokeBoost
          ..strokeJoin = StrokeJoin.round;
        for (final dir in [-1.0, 1.0]) {
          final lx = cx + dir * eyeOffsetX;
          final cat = Path()
            ..moveTo(lx - dir * s * 0.062, eyeY - s * 0.036)
            ..lineTo(lx + dir * s * 0.082, eyeY - s * 0.056)
            ..quadraticBezierTo(
              lx + dir * s * 0.072,
              eyeY + s * 0.044,
              lx,
              eyeY + s * 0.046,
            )
            ..quadraticBezierTo(
              lx - dir * s * 0.068,
              eyeY + s * 0.04,
              lx - dir * s * 0.062,
              eyeY - s * 0.036,
            )
            ..close();
          canvas.drawPath(cat, Paint()..color = const Color(0x22FFFFFF));
          canvas.drawPath(cat, framePaint);
        }
        canvas.drawLine(
          Offset(cx - eyeOffsetX + s * 0.06, eyeY - s * 0.015),
          Offset(cx + eyeOffsetX - s * 0.06, eyeY - s * 0.015),
          framePaint,
        );

      case AvatarEyewear.sunglasses:
        final darkFill = Paint()..color = const Color(0xFF0F172A);
        final borderPaint = Paint()
          ..color = eyewearColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.013 * strokeBoost;
        final glarePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..strokeWidth = s * 0.014
          ..strokeCap = StrokeCap.round;
        final lensW = s * 0.155;
        final lensH = s * 0.105;
        for (final dir in [-1.0, 1.0]) {
          final lx = cx + dir * eyeOffsetX;
          final rr = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(lx, eyeY), width: lensW, height: lensH),
            Radius.circular(s * 0.028),
          );
          canvas.drawRRect(rr, darkFill);
          canvas.drawRRect(rr, borderPaint);
          canvas.drawLine(
            Offset(lx - lensW * 0.22, eyeY - lensH * 0.2),
            Offset(lx + lensW * 0.08, eyeY + lensH * 0.2),
            glarePaint,
          );
        }
        canvas.drawLine(
          Offset(cx - eyeOffsetX + lensW / 2 - s * 0.01, eyeY - s * 0.012),
          Offset(cx + eyeOffsetX - lensW / 2 + s * 0.01, eyeY - s * 0.012),
          Paint()
            ..color = eyewearColor
            ..strokeWidth = s * 0.02 * strokeBoost,
        );

      case AvatarEyewear.aviators:
        final tintFill = Paint()..color = const Color(0xD81E293B);
        final rim = Paint()
          ..color = eyewearColor == const Color(0xFF1E293B)
              ? const Color(0xFFD97706)
              : eyewearColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.014 * strokeBoost;
        for (final dir in [-1.0, 1.0]) {
          final lx = cx + dir * eyeOffsetX;
          final tear = Path()
            ..moveTo(lx - s * 0.072, eyeY - s * 0.044)
            ..lineTo(lx + s * 0.072, eyeY - s * 0.044)
            ..quadraticBezierTo(
              lx + s * 0.076,
              eyeY + s * 0.062,
              lx + dir * s * 0.016,
              eyeY + s * 0.064,
            )
            ..quadraticBezierTo(
              lx - s * 0.072,
              eyeY + s * 0.048,
              lx - s * 0.072,
              eyeY - s * 0.044,
            )
            ..close();
          canvas.drawPath(tear, tintFill);
          canvas.drawPath(tear, rim);
        }
        canvas.drawLine(
          Offset(cx - eyeOffsetX + s * 0.04, eyeY - s * 0.044),
          Offset(cx + eyeOffsetX - s * 0.04, eyeY - s * 0.044),
          rim,
        );
    }
  }

  void _paintHeadwearAndHeadphones(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx,
    double ry, {
    required Color headwearColor,
    required Color shirt,
    required Color shirtAccent,
  }) {
    final hatShadow = _darken(headwearColor, 0.22);

    switch (config.headwear) {
      case AvatarHeadwear.none:
        break;

      case AvatarHeadwear.cap:
        final crown = Path()
          ..moveTo(cx - rx * 1.06, headCy - ry * 0.34)
          ..cubicTo(
            cx - rx * 1.02,
            headCy - ry * 1.24,
            cx + rx * 1.02,
            headCy - ry * 1.24,
            cx + rx * 1.06,
            headCy - ry * 0.34,
          )
          ..close();
        canvas.drawPath(crown, Paint()..color = headwearColor);
        final brim = Path()
          ..moveTo(cx - rx * 1.06, headCy - ry * 0.34)
          ..quadraticBezierTo(
            cx,
            headCy - ry * 0.62,
            cx + rx * 1.32,
            headCy - ry * 0.24,
          )
          ..quadraticBezierTo(
            cx + rx * 0.35,
            headCy - ry * 0.28,
            cx - rx * 1.06,
            headCy - ry * 0.34,
          )
          ..close();
        canvas.drawPath(brim, Paint()..color = hatShadow);

      case AvatarHeadwear.beanie:
        final dome = Path()
          ..moveTo(cx - rx * 1.06, headCy - ry * 0.36)
          ..cubicTo(
            cx - rx * 1.04,
            headCy - ry * 1.32,
            cx + rx * 1.04,
            headCy - ry * 1.32,
            cx + rx * 1.06,
            headCy - ry * 0.36,
          )
          ..close();
        canvas.drawPath(dome, Paint()..color = headwearColor);
        // Pom-pom
        canvas.drawCircle(
          Offset(cx, headCy - ry * 1.15),
          s * 0.048,
          Paint()..color = hatShadow,
        );
        // Folded knit cuff
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, headCy - ry * 0.42),
              width: rx * 2.22,
              height: s * 0.072,
            ),
            Radius.circular(s * 0.03),
          ),
          Paint()..color = hatShadow,
        );

      case AvatarHeadwear.headband:
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx, headCy - ry * 0.08),
            width: rx * 2.08,
            height: ry * 2.04,
          ),
          math.pi * 1.12,
          math.pi * 0.76,
          false,
          Paint()
            ..color = headwearColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.036
            ..strokeCap = StrokeCap.round,
        );

      case AvatarHeadwear.gradCap:
        // Base skull cap
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(
              cx - rx * 0.92,
              headCy - ry * 0.96,
              cx + rx * 0.92,
              headCy - ry * 0.45,
            ),
            topLeft: Radius.circular(s * 0.04),
            topRight: Radius.circular(s * 0.04),
          ),
          Paint()..color = headwearColor,
        );
        // Mortarboard diamond
        final board = Path()
          ..moveTo(cx, headCy - ry * 1.34)
          ..lineTo(cx + rx * 1.48, headCy - ry * 0.96)
          ..lineTo(cx, headCy - ry * 0.64)
          ..lineTo(cx - rx * 1.48, headCy - ry * 0.96)
          ..close();
        canvas.drawPath(board, Paint()..color = _darken(headwearColor, 0.14));
        // Gold tassel
        final tasselPaint = Paint()
          ..color = const Color(0xFFF59E0B)
          ..strokeWidth = s * 0.015
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(cx, headCy - ry * 0.98),
          Offset(cx + rx * 1.18, headCy - ry * 0.84),
          tasselPaint,
        );
        canvas.drawLine(
          Offset(cx + rx * 1.18, headCy - ry * 0.84),
          Offset(cx + rx * 1.22, headCy - ry * 0.35),
          tasselPaint,
        );

      case AvatarHeadwear.bucketHat:
        final crown = Path()
          ..moveTo(cx - rx * 0.95, headCy - ry * 0.45)
          ..lineTo(cx - rx * 0.78, headCy - ry * 1.16)
          ..quadraticBezierTo(cx, headCy - ry * 1.24, cx + rx * 0.78, headCy - ry * 1.16)
          ..lineTo(cx + rx * 0.95, headCy - ry * 0.45)
          ..close();
        canvas.drawPath(crown, Paint()..color = headwearColor);
        final brim = Path()
          ..moveTo(cx - rx * 1.42, headCy - ry * 0.22)
          ..quadraticBezierTo(cx, headCy - ry * 0.54, cx + rx * 1.42, headCy - ry * 0.22)
          ..quadraticBezierTo(cx, headCy - ry * 0.38, cx - rx * 1.42, headCy - ry * 0.22)
          ..close();
        canvas.drawPath(brim, Paint()..color = hatShadow);
    }

    if (config.earwear == AvatarEarwear.headphones) {
      final bandPaint = Paint()
        ..color = const Color(0xFF1E293B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.036
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx, headCy - ry * 0.06),
          width: rx * 2.26,
          height: ry * 2.26,
        ),
        math.pi * 1.02,
        math.pi * 0.96,
        false,
        bandPaint,
      );
      final cupPaint = Paint()
        ..color = config.shirtAccentColor.isNotEmpty ? shirtAccent : shirt;
      final cupRimPaint = Paint()..color = const Color(0xFF0F172A);
      for (final dir in [-1.0, 1.0]) {
        final ex = cx + dir * (rx * 1.08);
        final ey = headCy + s * 0.022;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(ex, ey),
              width: s * 0.068,
              height: s * 0.135,
            ),
            Radius.circular(s * 0.03),
          ),
          cupRimPaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(ex + dir * s * 0.008, ey),
              width: s * 0.038,
              height: s * 0.095,
            ),
            Radius.circular(s * 0.02),
          ),
          cupPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SamayAvatarPainter oldDelegate) =>
      oldDelegate.config != config || oldDelegate.focusRegion != focusRegion;
}

/// Opens a clean interactive zoom showcase modal for any user's avatar.
Future<void> showSamayAvatarInspectDialog(
  BuildContext context, {
  required String displayName,
  required AvatarConfig config,
  String? subtitle,
  Color? surfaceColor,
  Color? borderColor,
  Color? inkPrimary,
  Color? inkSecondary,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: surfaceColor ?? Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(color: borderColor ?? const Color(0x1F0F172A)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SamayAvatarWidget(
              config: config,
              size: 168,
              borderRadius: 48,
              interactive: true,
            ),
            const SizedBox(height: 14),
            Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: inkPrimary ?? const Color(0xFF0F172A),
              ),
            ),
            if (subtitle != null && subtitle.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  color: inkSecondary ?? const Color(0xFF64748B),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Tap avatar to wink',
              style: TextStyle(
                fontSize: 11,
                color: (inkSecondary ?? const Color(0xFF64748B))
                    .withValues(alpha: 0.75),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
