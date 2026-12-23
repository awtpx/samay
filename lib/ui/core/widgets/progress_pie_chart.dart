import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import 'motion_primitives.dart';

class ProgressPieChart extends StatelessWidget {
  const ProgressPieChart({
    super.key,
    required this.completedCount,
    required this.urgentCount,
    required this.totalCount,
  });

  final int completedCount;
  final int urgentCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;

    final safeTotal = math.max(1, totalCount);
    final pct = totalCount == 0
        ? 100
        : ((completedCount / safeTotal) * 100).round();
    final remainingCount = math.max(
      0,
      totalCount - completedCount - urgentCount,
    );

    final hasCustomPrimary =
        app.customThemes[tokens.mode]?.primary?.trim().isNotEmpty == true;
    final doneColor = hasCustomPrimary
        ? tokens.accentText
        : tokens.completedStatus.text;
    final urgentColor = tokens.urgentStatus.text;
    final trackColor = tokens.isDark
        ? const Color(0x1AFFFFFF)
        : const Color(0x0F404040);

    // 7-bar activity distribution (inspired by reference condition & balance strip)
    final weekdayBars = <double>[
      0.38,
      0.64,
      0.46,
      0.82,
      totalCount == 0 ? 0.35 : (0.35 + (pct / 100) * 0.65).clamp(0.35, 1.0),
      0.54,
      0.42,
    ];
    final todayIdx = (DateTime.now().weekday - 1).clamp(0, 6);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: tokens.surfaceBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x07000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Header Row matching Image 2 "Your condition" + segmented capsule
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your progress',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: app.fontStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: tokens.surfaceElevated,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.accent,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            '$completedCount/$totalCount done',
                            style: app.fontStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: tokens.accentInk,
                              tabularNums: true,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            urgentCount > 0 ? '$urgentCount urgent' : 'On track',
                            style: app.fontStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: urgentCount > 0
                                  ? urgentColor
                                  : tokens.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Balance Ring + Summary Bars Row (from Image 3 + Image 2)
          Row(
            children: [
              SizedBox(
                width: 86,
                height: 86,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: totalCount == 0
                            ? 1
                            : (completedCount / safeTotal).clamp(0.0, 1.0),
                      ),
                      duration: const Duration(milliseconds: 480),
                      curve: samayMotionCurve,
                      builder: (_, animCompleted, _) {
                        return TweenAnimationBuilder<double>(
                          tween: Tween<double>(
                            begin: 0,
                            end: totalCount == 0
                                ? 0
                                : (urgentCount / safeTotal).clamp(0.0, 1.0),
                          ),
                          duration: const Duration(milliseconds: 480),
                          curve: samayMotionCurve,
                          builder: (_, animUrgent, _) => CustomPaint(
                            size: const Size(86, 86),
                            painter: _DonutPainter(
                              completedRatio: animCompleted,
                              urgentRatio: animUrgent,
                              trackColor: trackColor,
                              completedColor: doneColor,
                              urgentColor: urgentColor,
                            ),
                          ),
                        );
                      },
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$pct%',
                          style: app.fontStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                            tabularNums: true,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          'BALANCE',
                          style: app.fontStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkMuted,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surfaceElevated,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'WORKLOAD',
                            style: app.fontStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkMuted,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            totalCount == 0
                                ? 'Clear'
                                : '$remainingCount left',
                            style: app.fontStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                              tabularNums: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 30,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: List.generate(weekdayBars.length, (i) {
                            final active = i == todayIdx;
                            return Expanded(
                              child: Center(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 320),
                                  curve: samayMotionCurve,
                                  width: 8,
                                  height: 10 + weekdayBars[i] * 20,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? (urgentCount > 0
                                              ? urgentColor
                                              : doneColor)
                                        : const Color(0x22404040),
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _LegendItem(
                color: doneColor,
                label: 'Done ($completedCount)',
                style: app.fontStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.inkSecondary,
                  tabularNums: true,
                ),
              ),
              _LegendItem(
                color: urgentColor,
                label: 'Urgent ($urgentCount)',
                style: app.fontStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.inkSecondary,
                  tabularNums: true,
                ),
              ),
              _LegendItem(
                color: tokens.inkMuted,
                label: 'Left ($remainingCount)',
                style: app.fontStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.inkSecondary,
                  tabularNums: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.style,
  });

  final Color color;
  final String label;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 6),
        Text(label, style: style),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.completedRatio,
    required this.urgentRatio,
    required this.trackColor,
    required this.completedColor,
    required this.urgentColor,
  });

  final double completedRatio;
  final double urgentRatio;
  final Color trackColor;
  final Color completedColor;
  final Color urgentColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 9.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, 2 * math.pi, false, trackPaint);

    const start = -math.pi / 2;
    final completedSweep = 2 * math.pi * completedRatio;
    final urgentSweep = 2 * math.pi * urgentRatio;

    if (urgentSweep > 0) {
      final urgentPaint = Paint()
        ..color = urgentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        start + completedSweep,
        urgentSweep,
        false,
        urgentPaint,
      );
    }

    if (completedSweep > 0) {
      final completedPaint = Paint()
        ..color = completedColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, start, completedSweep, false, completedPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      completedRatio != oldDelegate.completedRatio ||
      urgentRatio != oldDelegate.urgentRatio ||
      trackColor != oldDelegate.trackColor ||
      completedColor != oldDelegate.completedColor ||
      urgentColor != oldDelegate.urgentColor;
}
