import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';

class NetworkStatusDot extends StatefulWidget {
  const NetworkStatusDot({super.key, this.size = 9});

  final double size;

  @override
  State<NetworkStatusDot> createState() => _NetworkStatusDotState();
}

class _NetworkStatusDotState extends State<NetworkStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
      lowerBound: 0.18,
      upperBound: 1.0,
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = context.select<AppController, bool>((c) => c.isOnline);
    final haloSize = widget.size + 8;

    final dotColor = isOnline
        ? const Color(0xFF22C55E)
        : const Color(0xFFEF4444);
    final haloColor = dotColor.withValues(alpha: 0.22);

    final inner = Container(
      width: haloSize,
      height: haloSize,
      decoration: BoxDecoration(shape: BoxShape.circle, color: haloColor),
      alignment: Alignment.center,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
      ),
    );

    if (isOnline) return inner;
    return FadeTransition(opacity: _pulse, child: inner);
  }
}
