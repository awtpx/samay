import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';

class AnimatedFloatView extends StatefulWidget {
  const AnimatedFloatView({
    super.key,
    required this.child,
    this.distance = 4,
    this.duration = const Duration(milliseconds: 2400),
  });

  final Widget child;
  final double distance;
  final Duration duration;

  @override
  State<AnimatedFloatView> createState() => _AnimatedFloatViewState();
}

class _AnimatedFloatViewState extends State<AnimatedFloatView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, child) {
        final offset =
            -math.sin(_controller.value * 2 * math.pi) * (widget.distance / 2) -
            (widget.distance / 2);
        return Transform.translate(offset: Offset(0, offset), child: child);
      },
      child: widget.child,
    );
  }
}

class CartoonStudyOwl extends StatelessWidget {
  const CartoonStudyOwl({
    super.key,
    this.size = 86,
    this.invertedOnHero = false,
  });

  final double size;
  final bool invertedOnHero;

  @override
  Widget build(BuildContext context) {
    final tokens = context.watch<AppController>().tokens;
    final bodyColor = invertedOnHero
        ? const Color(0xFF1E293B)
        : (tokens.isDark ? const Color(0xFF3B82F6) : tokens.accent);
    final auraColor = invertedOnHero
        ? Colors.white.withValues(alpha: 0.22)
        : (tokens.isDark
            ? const Color(0x24FFFFFF)
            : tokens.accentSoft);

    return AnimatedFloatView(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _OwlPainter(
            bodyColor: bodyColor,
            auraColor: auraColor,
            isDark: tokens.isDark,
          ),
        ),
      ),
    );
  }
}

class _OwlPainter extends CustomPainter {
  const _OwlPainter({
    required this.bodyColor,
    required this.auraColor,
    this.isDark = false,
  });

  final Color bodyColor;
  final Color auraColor;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;
    canvas.save();
    canvas.scale(s, s);

    canvas.drawCircle(const Offset(50, 54), 42, Paint()..color = auraColor);

    // Body
    canvas.drawOval(
      const Rect.fromLTWH(24, 34, 52, 46),
      Paint()..color = bodyColor,
    );
    // Belly
    canvas.drawOval(
      const Rect.fromLTWH(34, 50, 32, 26),
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );

    // Eyes
    canvas.drawCircle(const Offset(40, 44), 9, Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(60, 44), 9, Paint()..color = Colors.white);
    canvas.drawCircle(
      const Offset(41, 44),
      4.5,
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawCircle(
      const Offset(59, 44),
      4.5,
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawCircle(const Offset(42.5, 42.5), 1.5, Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(60.5, 42.5), 1.5, Paint()..color = Colors.white);

    // Cheeks
    canvas.drawCircle(
      const Offset(32, 51),
      4,
      Paint()..color = const Color(0xFFFB7185).withValues(alpha: 0.65),
    );
    canvas.drawCircle(
      const Offset(68, 51),
      4,
      Paint()..color = const Color(0xFFFB7185).withValues(alpha: 0.65),
    );

    // Beak
    final beak = Path()
      ..moveTo(46, 49)
      ..lineTo(54, 49)
      ..lineTo(50, 56)
      ..close();
    canvas.drawPath(beak, Paint()..color = const Color(0xFFF59E0B));

    // Graduation cap
    final cap = Path()
      ..moveTo(50, 14)
      ..lineTo(76, 24)
      ..lineTo(50, 34)
      ..lineTo(24, 24)
      ..close();
    canvas.drawPath(cap, Paint()..color = const Color(0xFF0F172A));
    if (isDark) {
      canvas.drawPath(
        cap,
        Paint()
          ..color = const Color(0x40FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
    canvas.drawRect(
      const Rect.fromLTWH(36, 26, 28, 7),
      Paint()..color = const Color(0xFF0B1224),
    );
    // Tassel
    canvas.drawLine(
      const Offset(72, 25),
      const Offset(75, 39),
      Paint()
        ..color = const Color(0xFFFACC15)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(75, 40),
      2.8,
      Paint()..color = const Color(0xFFFACC15),
    );

    // Book held in front
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(30, 68, 40, 16),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF60A5FA),
    );
    canvas.drawLine(
      const Offset(50, 68),
      const Offset(50, 84),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.6,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OwlPainter oldDelegate) =>
      bodyColor != oldDelegate.bodyColor ||
      auraColor != oldDelegate.auraColor ||
      isDark != oldDelegate.isDark;
}

class CartoonBooksBuddy extends StatelessWidget {
  const CartoonBooksBuddy({super.key, this.size = 82});

  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.watch<AppController>().tokens;
    return AnimatedFloatView(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _BooksBuddyPainter(
            accent: tokens.accent,
            accentInk: tokens.accentInk,
            aura: tokens.accentSoft,
          ),
        ),
      ),
    );
  }
}

class _BooksBuddyPainter extends CustomPainter {
  const _BooksBuddyPainter({
    required this.accent,
    required this.accentInk,
    required this.aura,
  });

  final Color accent;
  final Color accentInk;
  final Color aura;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;
    canvas.save();
    canvas.scale(s, s);

    canvas.drawCircle(const Offset(50, 52), 40, Paint()..color = aura);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 62, 58, 18),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFF60A5FA),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26, 26, 48, 38),
        const Radius.circular(7),
      ),
      Paint()..color = accent,
    );
    canvas.drawCircle(const Offset(42, 42), 3, Paint()..color = accentInk);
    canvas.drawCircle(const Offset(58, 42), 3, Paint()..color = accentInk);
    final smile = Path()
      ..moveTo(43, 49)
      ..quadraticBezierTo(50, 55, 57, 49);
    canvas.drawPath(
      smile,
      Paint()
        ..color = accentInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      const Offset(77, 25),
      5,
      Paint()..color = const Color(0xFFFACC15),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BooksBuddyPainter oldDelegate) =>
      accent != oldDelegate.accent ||
      accentInk != oldDelegate.accentInk ||
      aura != oldDelegate.aura;
}

class CartoonUpdateBuddy extends StatelessWidget {
  const CartoonUpdateBuddy({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.watch<AppController>().tokens;
    return AnimatedFloatView(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _UpdateBuddyPainter(
            accent: tokens.accent,
            accentInk: tokens.accentInk,
            aura: tokens.accentSoft,
          ),
        ),
      ),
    );
  }
}

class _UpdateBuddyPainter extends CustomPainter {
  const _UpdateBuddyPainter({
    required this.accent,
    required this.accentInk,
    required this.aura,
  });

  final Color accent;
  final Color accentInk;
  final Color aura;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;
    canvas.save();
    canvas.scale(s, s);

    canvas.drawCircle(const Offset(50, 50), 40, Paint()..color = aura);
    final flame = Path()
      ..moveTo(44, 70)
      ..lineTo(50, 88)
      ..lineTo(56, 70)
      ..close();
    canvas.drawPath(flame, Paint()..color = const Color(0xFFFB7185));

    final finL = Path()
      ..moveTo(35, 56)
      ..lineTo(24, 70)
      ..lineTo(38, 68)
      ..close();
    final finR = Path()
      ..moveTo(65, 56)
      ..lineTo(76, 70)
      ..lineTo(62, 68)
      ..close();
    canvas.drawPath(finL, Paint()..color = const Color(0xFFF59E0B));
    canvas.drawPath(finR, Paint()..color = const Color(0xFFF59E0B));

    final rocket = Path()
      ..moveTo(50, 14)
      ..quadraticBezierTo(68, 34, 64, 70)
      ..lineTo(36, 70)
      ..quadraticBezierTo(32, 34, 50, 14)
      ..close();
    canvas.drawPath(rocket, Paint()..color = accent);
    canvas.drawCircle(const Offset(50, 42), 7, Paint()..color = accentInk);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _UpdateBuddyPainter oldDelegate) =>
      accent != oldDelegate.accent ||
      accentInk != oldDelegate.accentInk ||
      aura != oldDelegate.aura;
}
