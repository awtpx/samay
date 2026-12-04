import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/attendance_models.dart';
import '../../../../utils/attendance_logic.dart';
import '../../../../utils/time_utils.dart';
import '../../../core/state/app_controller.dart';
import '../../../core/widgets/motion_primitives.dart';

class AttendanceHeroCard extends StatelessWidget {
  const AttendanceHeroCard({
    super.key,
    required this.overallAttended,
    required this.overallConducted,
    required this.overallPercentage,
    required this.eligibility,
    required this.fetchedAt,
    this.semesterLabel,
    required this.hasSimulation,
    required this.syncing,
    required this.onSyncPress,
    required this.onResetSimulation,
  });

  final int overallAttended;
  final int overallConducted;
  final double overallPercentage;
  final ExamEligibilitySummary eligibility;
  final int fetchedAt;
  final String? semesterLabel;
  final bool hasSimulation;
  final bool syncing;
  final VoidCallback onSyncPress;
  final VoidCallback onResetSimulation;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;

    final palette = !eligibility.overallEligible
        ? tokens.urgentStatus
        : eligibility.allSubjectsEligible
        ? tokens.completedStatus
        : tokens.dueSoonStatus;

    final absentHrs = math.max(0, overallConducted - overallAttended);
    final timeStr = hasSimulation ? 'SIMULATION' : formatRelativeTime(fetchedAt);
    final headerLabel = [
      if (semesterLabel != null && semesterLabel!.isNotEmpty)
        semesterLabel!.toUpperCase(),
      if (timeStr.isNotEmpty) timeStr.toUpperCase(),
    ].join(' • ');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: tokens.surfaceBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  headerLabel.isNotEmpty ? headerLabel : 'CUE PORTAL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: app.fontStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkMuted,
                    letterSpacing: 1.15,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.bg,
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(color: palette.border),
                ),
                child: Text(
                  eligibility.statusHeadline,
                  style: app.fontStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Balance Ring + Right Key/Value Metrics (from Image 3 + Image 1)
          Row(
            children: [
              SizedBox(
                width: 104,
                height: 104,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0,
                        end: (overallPercentage / 100.0).clamp(0.0, 1.0),
                      ),
                      duration: const Duration(milliseconds: 460),
                      curve: samayMotionCurve,
                      builder: (_, animRatio, _) => CustomPaint(
                        size: const Size(104, 104),
                        painter: _HeroRingPainter(
                          ratio: animRatio,
                          color: palette.text,
                          trackColor: const Color(0x0F404040),
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${overallPercentage.toStringAsFixed(1)}%',
                          style: app.fontStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                            tabularNums: true,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          'OVERALL',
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
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _MetricRow(
                      label: 'Attended',
                      value: '$overallAttended / $overallConducted hrs',
                      app: app,
                    ),
                    const SizedBox(height: 8),
                    _MetricRow(
                      label: 'Absent',
                      value: '$absentHrs hrs',
                      app: app,
                    ),
                    const SizedBox(height: 8),
                    _MetricRow(
                      label: 'Exam Target',
                      value: '$overallEligibilityThreshold% min',
                      app: app,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      eligibility.overallAdvice.message,
                      style: app.fontStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Rule Status Pills
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _RulePill(
                label: 'Overall >=$overallEligibilityThreshold%',
                ok: eligibility.overallEligible,
                app: app,
              ),
              _RulePill(
                label: 'Subject >=$subjectEligibilityThreshold%',
                ok: eligibility.allSubjectsEligible,
                app: app,
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Image 1 "Switch / Withdraw" style dual pill action bar
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.accent,
                    foregroundColor: tokens.accentInk,
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: syncing ? null : onSyncPress,
                  icon: const Icon(LucideIcons.refreshCw, size: 14),
                  label: Text(
                    syncing ? 'Syncing...' : 'Sync Portal',
                    style: app.fontStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.accentInk,
                    ),
                  ),
                ),
              ),
              if (hasSimulation) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      side: BorderSide(color: tokens.surfaceBorder),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: onResetSimulation,
                    icon: Icon(
                      LucideIcons.rotateCcw,
                      size: 14,
                      color: tokens.inkPrimary,
                    ),
                    label: Text(
                      'Reset Preview',
                      style: app.fontStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.app,
  });

  final String label;
  final String value;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: app.fontStyle(fontSize: 12, color: tokens.inkMuted),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: app.fontStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: tokens.inkPrimary,
              tabularNums: true,
            ),
          ),
        ),
      ],
    );
  }
}

class _RulePill extends StatelessWidget {
  const _RulePill({
    required this.label,
    required this.ok,
    required this.app,
  });

  final String label;
  final bool ok;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final color = ok
        ? app.tokens.completedStatus.text
        : app.tokens.urgentStatus.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: app.tokens.surfaceElevated,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? LucideIcons.circleCheck : LucideIcons.circleX,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: app.fontStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: app.tokens.inkPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroRingPainter extends CustomPainter {
  const _HeroRingPainter({
    required this.ratio,
    required this.color,
    required this.trackColor,
  });

  final double ratio;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (ratio > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * ratio,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeroRingPainter oldDelegate) =>
      ratio != oldDelegate.ratio ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor;
}
