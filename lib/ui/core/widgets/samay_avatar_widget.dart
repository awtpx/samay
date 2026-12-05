import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../domain/models/avatar_models.dart';

class SamayAvatarWidget extends StatelessWidget {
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
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = isCircle ? size / 2 : (borderRadius ?? size * 0.32);
    final dotSize = math.max(9.0, size * 0.24);
    final editSize = math.max(18.0, size * 0.34);

    final avatarBody = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? const Color(0x1F0F172A),
          width: borderWidth,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          size: Size.square(size),
          painter: _SamayAvatarPainter(config),
        ),
      ),
    );

    final stacked = Stack(
      clipBehavior: Clip.none,
      children: [
        avatarBody,
        if (showOnlineDot)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOnline
                    ? (onlineDotActiveColor ?? const Color(0xFF16A34A))
                    : (onlineDotInactiveColor ?? const Color(0xFF94A3B8)),
                border: Border.all(
                  color: onlineDotBgColor ?? Colors.white,
                  width: size >= 52 ? 2.4 : 1.8,
                ),
              ),
            ),
          ),
        if (showEditBadge)
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              width: editSize,
              height: editSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: editBadgeBgColor ?? const Color(0xFF0070F3),
                border: Border.all(
                  color: onlineDotBgColor ?? Colors.white,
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
                color: editBadgeIconColor ?? Colors.white,
              ),
            ),
          ),
      ],
    );

    if (onTap == null) return stacked;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: stacked,
    );
  }
}

class _SamayAvatarPainter extends CustomPainter {
  const _SamayAvatarPainter(this.config);

  final AvatarConfig config;

  Color _darken(Color c, double amount) =>
      Color.lerp(c, Colors.black, amount) ?? c;

  Color _lighten(Color c, double amount) =>
      Color.lerp(c, Colors.white, amount) ?? c;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final cx = size.width * 0.5;

    final bgColor = parseAvatarHex(config.bgColor, const Color(0xFFE8F1FE));
    final skin = parseAvatarHex(config.skinColor, const Color(0xFFE0A882));
    final skinShadow = _darken(skin, 0.14);
    final cheekTint = Color.lerp(skin, const Color(0xFFE11D48), 0.18) ?? skin;
    final hair = parseAvatarHex(config.hairColor, const Color(0xFF1A1D24));
    final hairHighlight = _lighten(hair, 0.18);
    final hairShadow = _darken(hair, 0.2);
    final shirt = parseAvatarHex(config.shirtColor, const Color(0xFF0070F3));
    final shirtShadow = _darken(shirt, 0.18);
    final shirtHighlight = _lighten(shirt, 0.14);

    // 1. Background + gentle radial vignette
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = bgColor,
    );
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.25),
        radius: 0.9,
        colors: [
          Colors.white.withValues(alpha: 0.48),
          bgColor.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, glowPaint);

    // Proportions slightly tuned per gender preset
    final isMale = config.gender == AvatarGender.male;
    final isFemale = config.gender == AvatarGender.female;

    final headRadiusX = s * (isMale ? 0.235 : (isFemale ? 0.215 : 0.225));
    final headRadiusY = s * (isMale ? 0.255 : 0.248);
    final headCy = s * 0.44;
    final shoulderTopY = s * 0.725;

    // 2. Back Hair Layer (drawn behind shoulders & ears)
    _paintBackHair(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      headRadiusY,
      hair,
      hairShadow,
    );

    // 3. Neck & Shirt / Outfit Layer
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
    );

    // 4. Ears
    final earPaint = Paint()..color = skin;
    final earInnerPaint = Paint()..color = skinShadow.withValues(alpha: 0.55);
    final earY = headCy + s * 0.025;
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
    }

    // 5. Head / Jaw Silhouette
    final headPath = Path();
    if (isMale) {
      // Slightly squarer jawline
      headPath.moveTo(cx - headRadiusX, headCy - headRadiusY * 0.15);
      headPath.cubicTo(
        cx - headRadiusX,
        headCy - headRadiusY * 1.02,
        cx + headRadiusX,
        headCy - headRadiusY * 1.02,
        cx + headRadiusX,
        headCy - headRadiusY * 0.15,
      );
      headPath.cubicTo(
        cx + headRadiusX,
        headCy + headRadiusY * 0.62,
        cx + headRadiusX * 0.62,
        headCy + headRadiusY,
        cx,
        headCy + headRadiusY,
      );
      headPath.cubicTo(
        cx - headRadiusX * 0.62,
        headCy + headRadiusY,
        cx - headRadiusX,
        headCy + headRadiusY * 0.62,
        cx - headRadiusX,
        headCy - headRadiusY * 0.15,
      );
    } else {
      // Soft rounded / tapered face
      headPath.moveTo(cx - headRadiusX, headCy - headRadiusY * 0.12);
      headPath.cubicTo(
        cx - headRadiusX,
        headCy - headRadiusY * 1.02,
        cx + headRadiusX,
        headCy - headRadiusY * 1.02,
        cx + headRadiusX,
        headCy - headRadiusY * 0.12,
      );
      headPath.cubicTo(
        cx + headRadiusX,
        headCy + headRadiusY * 0.58,
        cx + headRadiusX * 0.52,
        headCy + headRadiusY * 0.98,
        cx,
        headCy + headRadiusY * 0.98,
      );
      headPath.cubicTo(
        cx - headRadiusX * 0.52,
        headCy + headRadiusY * 0.98,
        cx - headRadiusX,
        headCy + headRadiusY * 0.58,
        cx - headRadiusX,
        headCy - headRadiusY * 0.12,
      );
    }
    headPath.close();
    canvas.drawPath(headPath, Paint()..color = skin);

    // Subtle cheek blush
    final cheekPaint = Paint()
      ..color = cheekTint.withValues(alpha: isFemale ? 0.34 : 0.18);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - headRadiusX * 0.54, headCy + s * 0.055),
        width: s * 0.075,
        height: s * 0.042,
      ),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + headRadiusX * 0.54, headCy + s * 0.055),
        width: s * 0.075,
        height: s * 0.042,
      ),
      cheekPaint,
    );

    // 6. Facial Features (Eyes, Brows, Nose, Mouth)
    _paintFaceFeatures(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      hairShadow: hairShadow,
      skinShadow: skinShadow,
      isMale: isMale,
      isFemale: isFemale,
    );

    // 7. Front Hair Layer (above forehead & sides)
    if (config.accessory != AvatarAccessory.cap) {
      _paintFrontHair(
        canvas,
        s,
        cx,
        headCy,
        headRadiusX,
        headRadiusY,
        hair,
        hairHighlight,
        hairShadow,
      );
    } else {
      // Minimal sideburn hair under cap
      final sidePaint = Paint()..color = hair;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            cx - headRadiusX * 0.98,
            headCy - headRadiusY * 0.25,
            s * 0.036,
            s * 0.08,
          ),
          Radius.circular(s * 0.02),
        ),
        sidePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            cx + headRadiusX * 0.98 - s * 0.036,
            headCy - headRadiusY * 0.25,
            s * 0.036,
            s * 0.08,
          ),
          Radius.circular(s * 0.02),
        ),
        sidePaint,
      );
    }

    // 8. Accessories Layer
    _paintAccessory(
      canvas,
      s,
      cx,
      headCy,
      headRadiusX,
      headRadiusY,
      shirt,
      shirtShadow,
    );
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
  ) {
    final backPaint = Paint()..color = hairShadow;
    final mainPaint = Paint()..color = hair;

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
        final path = Path()
          ..moveTo(cx - rx * 1.15, headCy - ry * 0.35)
          ..quadraticBezierTo(
            cx - rx * 1.48,
            headCy + ry * 0.45,
            cx - rx * 1.28,
            s * 0.88,
          )
          ..quadraticBezierTo(
            cx - rx * 0.85,
            s * 0.93,
            cx - rx * 0.4,
            s * 0.85,
          )
          ..lineTo(cx + rx * 0.4, s * 0.85)
          ..quadraticBezierTo(
            cx + rx * 0.85,
            s * 0.93,
            cx + rx * 1.28,
            s * 0.88,
          )
          ..quadraticBezierTo(
            cx + rx * 1.48,
            headCy + ry * 0.45,
            cx + rx * 1.15,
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
          Paint()..color = const Color(0xFFE2E8F0),
        );
      case AvatarHairStyle.bun:
        canvas.drawCircle(
          Offset(cx, headCy - ry * 1.12),
          s * 0.115,
          mainPaint,
        );
        canvas.drawCircle(
          Offset(cx, headCy - ry * 1.14),
          s * 0.085,
          backPaint,
        );
      case AvatarHairStyle.curly:
        final puffPaint = mainPaint;
        for (var i = 0; i < 7; i++) {
          final angle = math.pi + (i / 6) * math.pi;
          final px = cx + math.cos(angle) * rx * 1.08;
          final py = headCy - ry * 0.12 + math.sin(angle) * ry * 1.02;
          canvas.drawCircle(Offset(px, py), s * 0.085, puffPaint);
        }
      case AvatarHairStyle.shortCrop:
      case AvatarHairStyle.spiky:
      case AvatarHairStyle.sidePart:
      case AvatarHairStyle.buzz:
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
  }) {
    final neckW = s * (isMale ? 0.165 : 0.145);
    final neckTop = headCy + headRadiusY * 0.75;
    final neckRect = Rect.fromLTRB(
      cx - neckW / 2,
      neckTop,
      cx + neckW / 2,
      shoulderTopY + s * 0.08,
    );
    canvas.drawRect(neckRect, Paint()..color = skin);
    canvas.drawRect(
      Rect.fromLTRB(
        neckRect.left,
        neckRect.top,
        neckRect.right,
        neckTop + s * 0.055,
      ),
      Paint()..color = skinShadow.withValues(alpha: 0.45),
    );

    final shoulderHalf = s * (isMale ? 0.37 : (isFemale ? 0.33 : 0.35));
    final bodyPath = Path()
      ..moveTo(cx - neckW * 0.65, shoulderTopY)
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
        cx + neckW * 0.65,
        shoulderTopY,
      )
      ..close();

    canvas.drawPath(bodyPath, Paint()..color = shirt);

    // Subtle chest highlight
    final shinePath = Path()
      ..moveTo(cx - shoulderHalf * 0.55, size.height)
      ..quadraticBezierTo(
        cx,
        shoulderTopY + s * 0.12,
        cx + shoulderHalf * 0.55,
        size.height,
      )
      ..close();
    canvas.drawPath(
      shinePath,
      Paint()..color = shirtHighlight.withValues(alpha: 0.14),
    );

    // Neckline / Outfit style detail
    switch (config.shirtStyle) {
      case AvatarShirtStyle.crewTee:
        final collarPath = Path()
          ..moveTo(cx - neckW * 0.68, shoulderTopY)
          ..quadraticBezierTo(cx, shoulderTopY + s * 0.095, cx + neckW * 0.68, shoulderTopY);
        canvas.drawPath(
          collarPath,
          Paint()
            ..color = skin
            ..style = PaintingStyle.fill,
        );
        canvas.drawPath(
          collarPath,
          Paint()
            ..color = shirtShadow
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.026
            ..strokeCap = StrokeCap.round,
        );
      case AvatarShirtStyle.vNeck:
        final vPath = Path()
          ..moveTo(cx - neckW * 0.65, shoulderTopY)
          ..lineTo(cx, shoulderTopY + s * 0.115)
          ..lineTo(cx + neckW * 0.65, shoulderTopY)
          ..close();
        canvas.drawPath(vPath, Paint()..color = skin);
        canvas.drawPath(
          vPath,
          Paint()
            ..color = shirtShadow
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
        // Left & right polo lapels
        final leftLapel = Path()
          ..moveTo(cx - neckW * 0.65, shoulderTopY)
          ..lineTo(cx - s * 0.015, shoulderTopY + s * 0.095)
          ..lineTo(cx - neckW * 0.85, shoulderTopY + s * 0.075)
          ..close();
        final rightLapel = Path()
          ..moveTo(cx + neckW * 0.65, shoulderTopY)
          ..lineTo(cx + s * 0.015, shoulderTopY + s * 0.095)
          ..lineTo(cx + neckW * 0.85, shoulderTopY + s * 0.075)
          ..close();
        final lapelPaint = Paint()..color = shirtShadow;
        canvas.drawPath(leftLapel, lapelPaint);
        canvas.drawPath(rightLapel, lapelPaint);
        canvas.drawLine(
          Offset(cx, shoulderTopY + s * 0.09),
          Offset(cx, shoulderTopY + s * 0.17),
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
            ..strokeWidth = s * 0.048
            ..strokeCap = StrokeCap.round,
        );
        // Drawstrings
        final stringPaint = Paint()
          ..color = const Color(0xFFF8FAFC)
          ..strokeWidth = s * 0.016
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(cx - s * 0.048, shoulderTopY + s * 0.078),
          Offset(cx - s * 0.048, shoulderTopY + s * 0.195),
          stringPaint,
        );
        canvas.drawLine(
          Offset(cx + s * 0.048, shoulderTopY + s * 0.078),
          Offset(cx + s * 0.048, shoulderTopY + s * 0.18),
          stringPaint,
        );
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
    required bool isMale,
    required bool isFemale,
  }) {
    final eyeY = headCy + s * 0.005;
    final eyeOffsetX = rx * 0.42;
    final eyeColor = const Color(0xFF1E293B);

    // Eyebrows
    final browPaint = Paint()
      ..color = hairShadow.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * (isMale ? 0.022 : 0.016);
    final browY = eyeY - s * 0.056;
    for (final dir in [-1.0, 1.0]) {
      final bx = cx + dir * eyeOffsetX;
      canvas.drawPath(
        Path()
          ..moveTo(bx - s * 0.042, browY + s * 0.005)
          ..quadraticBezierTo(bx, browY - s * 0.012, bx + s * 0.042, browY + s * 0.004),
        browPaint,
      );
    }

    // Eyes
    void drawClassicEye(double ex, bool withLash) {
      canvas.drawCircle(
        Offset(ex, eyeY),
        s * 0.027,
        Paint()..color = eyeColor,
      );
      canvas.drawCircle(
        Offset(ex - s * 0.008, eyeY - s * 0.009),
        s * 0.009,
        Paint()..color = Colors.white,
      );
      if (withLash) {
        canvas.drawLine(
          Offset(ex + s * 0.02, eyeY - s * 0.014),
          Offset(ex + s * 0.036, eyeY - s * 0.026),
          Paint()
            ..color = eyeColor
            ..strokeWidth = s * 0.011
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
          ..color = eyeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.018
          ..strokeCap = StrokeCap.round,
      );
    }

    switch (config.eyeStyle) {
      case AvatarEyeStyle.classic:
        drawClassicEye(cx - eyeOffsetX, false);
        drawClassicEye(cx + eyeOffsetX, isFemale);
        if (isFemale) {
          canvas.drawLine(
            Offset(cx - eyeOffsetX - s * 0.02, eyeY - s * 0.014),
            Offset(cx - eyeOffsetX - s * 0.036, eyeY - s * 0.026),
            Paint()
              ..color = eyeColor
              ..strokeWidth = s * 0.011
              ..strokeCap = StrokeCap.round,
          );
        }
      case AvatarEyeStyle.happy:
        drawHappyEye(cx - eyeOffsetX);
        drawHappyEye(cx + eyeOffsetX);
      case AvatarEyeStyle.relaxed:
        for (final ex in [cx - eyeOffsetX, cx + eyeOffsetX]) {
          canvas.drawLine(
            Offset(ex - s * 0.03, eyeY),
            Offset(ex + s * 0.03, eyeY),
            Paint()
              ..color = eyeColor
              ..strokeWidth = s * 0.018
              ..strokeCap = StrokeCap.round,
          );
        }
      case AvatarEyeStyle.wink:
        drawClassicEye(cx - eyeOffsetX, isFemale);
        drawHappyEye(cx + eyeOffsetX);
    }

    // Subtle Nose
    canvas.drawPath(
      Path()
        ..moveTo(cx - s * 0.012, headCy + s * 0.058)
        ..quadraticBezierTo(cx, headCy + s * 0.072, cx + s * 0.015, headCy + s * 0.056),
      Paint()
        ..color = skinShadow.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.013
        ..strokeCap = StrokeCap.round,
    );

    // Mouth
    final mouthY = headCy + s * 0.115;
    final mouthPaint = Paint()
      ..color = const Color(0xFF7C2D12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.017
      ..strokeCap = StrokeCap.round;

    switch (config.mouthStyle) {
      case AvatarMouthStyle.smile:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.052, mouthY - s * 0.008)
            ..quadraticBezierTo(cx, mouthY + s * 0.036, cx + s * 0.052, mouthY - s * 0.008),
          mouthPaint,
        );
      case AvatarMouthStyle.grin:
        final grinPath = Path()
          ..moveTo(cx - s * 0.06, mouthY - s * 0.01)
          ..quadraticBezierTo(cx, mouthY + s * 0.055, cx + s * 0.06, mouthY - s * 0.01)
          ..close();
        canvas.drawPath(grinPath, Paint()..color = Colors.white);
        canvas.drawPath(grinPath, mouthPaint);
      case AvatarMouthStyle.calm:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.038, mouthY + s * 0.004)
            ..quadraticBezierTo(cx, mouthY + s * 0.014, cx + s * 0.038, mouthY + s * 0.004),
          mouthPaint,
        );
      case AvatarMouthStyle.smirk:
        canvas.drawPath(
          Path()
            ..moveTo(cx - s * 0.04, mouthY + s * 0.006)
            ..quadraticBezierTo(cx + s * 0.025, mouthY + s * 0.024, cx + s * 0.055, mouthY - s * 0.012),
          mouthPaint,
        );
    }
  }

  void _paintFrontHair(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx,
    double ry,
    Color hair,
    Color hairHighlight,
    Color hairShadow,
  ) {
    final mainPaint = Paint()..color = hair;
    final sheenPaint = Paint()
      ..color = hairHighlight.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.018
      ..strokeCap = StrokeCap.round;

    switch (config.hairStyle) {
      case AvatarHairStyle.shortCrop:
        final path = Path()
          ..moveTo(cx - rx * 1.02, headCy - ry * 0.14)
          ..cubicTo(
            cx - rx * 1.06,
            headCy - ry * 1.18,
            cx + rx * 1.06,
            headCy - ry * 1.18,
            cx + rx * 1.02,
            headCy - ry * 0.14,
          )
          ..quadraticBezierTo(
            cx + rx * 0.55,
            headCy - ry * 0.55,
            cx,
            headCy - ry * 0.52,
          )
          ..quadraticBezierTo(
            cx - rx * 0.55,
            headCy - ry * 0.55,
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
            headCy - ry * 1.05,
            cx + rx * 0.98,
            headCy - ry * 1.05,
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
        canvas.drawPath(path, Paint()..color = hair.withValues(alpha: 0.9));
      case AvatarHairStyle.spiky:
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
      case AvatarHairStyle.sidePart:
        final path = Path()
          ..moveTo(cx - rx * 1.03, headCy - ry * 0.12)
          ..cubicTo(
            cx - rx * 1.08,
            headCy - ry * 1.18,
            cx + rx * 1.1,
            headCy - ry * 1.22,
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
      case AvatarHairStyle.curly:
        for (var i = 0; i < 6; i++) {
          final t = i / 5.0;
          final x = cx - rx * 0.85 + t * (rx * 1.7);
          final y = headCy - ry * (0.72 + math.sin(t * math.pi) * 0.25);
          canvas.drawCircle(Offset(x, y), s * 0.088, mainPaint);
        }
      case AvatarHairStyle.longStraight:
      case AvatarHairStyle.wavyShoulder:
      case AvatarHairStyle.bob:
        final path = Path()
          ..moveTo(cx - rx * 1.06, headCy - ry * 0.08)
          ..cubicTo(
            cx - rx * 1.06,
            headCy - ry * 1.14,
            cx + rx * 1.06,
            headCy - ry * 1.14,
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
      case AvatarHairStyle.bun:
        final path = Path()
          ..moveTo(cx - rx * 1.02, headCy - ry * 0.14)
          ..cubicTo(
            cx - rx * 1.02,
            headCy - ry * 1.1,
            cx + rx * 1.02,
            headCy - ry * 1.1,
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

    // Subtle sheen arc on hair crown
    canvas.drawPath(
      Path()
        ..moveTo(cx - rx * 0.45, headCy - ry * 0.88)
        ..quadraticBezierTo(cx, headCy - ry * 0.98, cx + rx * 0.42, headCy - ry * 0.84),
      sheenPaint,
    );
  }

  void _paintAccessory(
    Canvas canvas,
    double s,
    double cx,
    double headCy,
    double rx,
    double ry,
    Color shirt,
    Color shirtShadow,
  ) {
    final eyeY = headCy + s * 0.005;
    final eyeOffsetX = rx * 0.42;

    switch (config.accessory) {
      case AvatarAccessory.none:
        break;
      case AvatarAccessory.glasses:
        final framePaint = Paint()
          ..color = const Color(0xFF1E293B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.017;
        final glassFill = Paint()..color = const Color(0x22FFFFFF);
        final lensW = s * 0.145;
        final lensH = s * 0.098;
        final leftRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx - eyeOffsetX, eyeY), width: lensW, height: lensH),
          Radius.circular(s * 0.025),
        );
        final rightRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx + eyeOffsetX, eyeY), width: lensW, height: lensH),
          Radius.circular(s * 0.025),
        );
        canvas.drawRRect(leftRect, glassFill);
        canvas.drawRRect(rightRect, glassFill);
        canvas.drawRRect(leftRect, framePaint);
        canvas.drawRRect(rightRect, framePaint);
        canvas.drawLine(
          Offset(cx - eyeOffsetX + lensW / 2, eyeY),
          Offset(cx + eyeOffsetX - lensW / 2, eyeY),
          framePaint,
        );
      case AvatarAccessory.roundGlasses:
        final framePaint = Paint()
          ..color = const Color(0xFF334155)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.016;
        final r = s * 0.066;
        canvas.drawCircle(Offset(cx - eyeOffsetX, eyeY), r, framePaint);
        canvas.drawCircle(Offset(cx + eyeOffsetX, eyeY), r, framePaint);
        canvas.drawLine(
          Offset(cx - eyeOffsetX + r, eyeY),
          Offset(cx + eyeOffsetX - r, eyeY),
          framePaint,
        );
      case AvatarAccessory.sunglasses:
        final darkFill = Paint()..color = const Color(0xFF0F172A);
        final glarePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.25)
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
            ..color = const Color(0xFF0F172A)
            ..strokeWidth = s * 0.02,
        );
      case AvatarAccessory.headphones:
        final bandPaint = Paint()
          ..color = const Color(0xFF1E293B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.036
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx, headCy - ry * 0.05),
            width: rx * 2.24,
            height: ry * 2.24,
          ),
          math.pi * 1.02,
          math.pi * 0.96,
          false,
          bandPaint,
        );
        final cupPaint = Paint()..color = shirt;
        final cupRimPaint = Paint()..color = const Color(0xFF0F172A);
        for (final dir in [-1.0, 1.0]) {
          final ex = cx + dir * (rx * 1.08);
          final ey = headCy + s * 0.02;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(ex, ey), width: s * 0.068, height: s * 0.135),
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
      case AvatarAccessory.cap:
        final crown = Path()
          ..moveTo(cx - rx * 1.05, headCy - ry * 0.34)
          ..cubicTo(
            cx - rx * 1.02,
            headCy - ry * 1.24,
            cx + rx * 1.02,
            headCy - ry * 1.24,
            cx + rx * 1.05,
            headCy - ry * 0.34,
          )
          ..close();
        canvas.drawPath(crown, Paint()..color = shirt);
        // Cap brim
        final brim = Path()
          ..moveTo(cx - rx * 1.06, headCy - ry * 0.34)
          ..quadraticBezierTo(
            cx,
            headCy - ry * 0.62,
            cx + rx * 1.32,
            headCy - ry * 0.25,
          )
          ..quadraticBezierTo(
            cx + rx * 0.35,
            headCy - ry * 0.28,
            cx - rx * 1.06,
            headCy - ry * 0.34,
          )
          ..close();
        canvas.drawPath(brim, Paint()..color = shirtShadow);
    }
  }

  @override
  bool shouldRepaint(covariant _SamayAvatarPainter oldDelegate) =>
      oldDelegate.config != config;
}
