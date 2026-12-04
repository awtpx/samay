import 'package:flutter/material.dart';

/// Shared easing curve tuned for crisp, modern mobile interfaces.
const Curve samayMotionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

/// Subtle one-shot entrance motion (opacity + vertical settle) for cards
/// and sections using a single `Ticker`-backed `AnimationController` (no Timers).
class MotionReveal extends StatefulWidget {
  const MotionReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 280),
    this.offsetY = 10.0,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<MotionReveal> createState() => _MotionRevealState();
}

class _MotionRevealState extends State<MotionReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final totalMs =
        widget.duration.inMilliseconds + widget.delay.inMilliseconds;
    final safeTotalMs = totalMs > 0 ? totalMs : 1;
    final beginInterval = (widget.delay.inMilliseconds / safeTotalMs).clamp(
      0.0,
      0.9,
    );
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: safeTotalMs),
    );
    _curved = CurvedAnimation(
      parent: _controller,
      curve: Interval(beginInterval, 1.0, curve: samayMotionCurve),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curved,
      builder: (_, child) {
        final v = _curved.value.clamp(0.0, 1.0);
        if (v == 1.0) return child ?? const SizedBox.shrink();
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, (1.0 - v) * widget.offsetY),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Tactile press micro-scale wrapper using raw pointer observation so it never
/// competes in Flutter's gesture arena with child `InkWell`s or scrollables.
class MotionPressable extends StatefulWidget {
  const MotionPressable({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final bool enabled;

  @override
  State<MotionPressable> createState() => _MotionPressableState();
}

class _MotionPressableState extends State<MotionPressable> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (!widget.enabled || _pressed == next) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _pressed ? 100 : 180),
        curve: _pressed ? Curves.easeOut : samayMotionCurve,
        child: widget.child,
      ),
    );
  }
}

/// Crisp scale + fade entrance for centered modal dialogs.
class MotionModalEntrance extends StatelessWidget {
  const MotionModalEntrance({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 220),
      curve: samayMotionCurve,
      builder: (_, t, inner) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.95 + (0.05 * t), child: inner),
      ),
      child: child,
    );
  }
}

/// Smooth slide + fade entrance for bottom drawers, banners, and toasts.
class MotionSlideEntrance extends StatelessWidget {
  const MotionSlideEntrance({
    super.key,
    required this.child,
    this.beginOffsetY = 24.0,
    this.duration = const Duration(milliseconds: 250),
  });

  final Widget child;
  final double beginOffsetY;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      curve: samayMotionCurve,
      builder: (_, t, inner) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1.0 - t) * beginOffsetY),
          child: inner,
        ),
      ),
      child: child,
    );
  }
}
