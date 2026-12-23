import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';

class AtomBackground extends StatefulWidget {
  const AtomBackground({super.key});

  @override
  State<AtomBackground> createState() => _AtomBackgroundState();
}

class _AtomBackgroundState extends State<AtomBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 45),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      if (_controller.isAnimating) _controller.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.select<AppController, bool>((c) => c.tokens.isDark);
    final ringColor = isDark
        ? const Color(0x14FFFFFF)
        : const Color(0x0B141414);
    final axisColor = isDark
        ? const Color(0x0BFFFFFF)
        : const Color(0x07141414);
    final orbColor = isDark
        ? const Color(0x09FFFFFF)
        : const Color(0x06141414);
    final dotColor = isDark
        ? const Color(0xFFFFFFFF).withValues(alpha: 0.22)
        : const Color(0xFF141414).withValues(alpha: 0.14);

    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -78,
            right: -78,
            width: 280,
            height: 280,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(width: 280, height: 0.8, color: axisColor),
                Container(width: 0.8, height: 280, color: axisColor),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (_, child) => Transform.rotate(
                    angle: _controller.value * 2 * math.pi,
                    child: child,
                  ),
                  child: Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: ringColor, width: 1),
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Transform.translate(
                        offset: const Offset(0, -2.5),
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dotColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: -90,
            left: -90,
            width: 240,
            height: 240,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: orbColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
