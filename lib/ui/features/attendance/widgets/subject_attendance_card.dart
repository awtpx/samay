import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/attendance_models.dart';
import '../../../../utils/attendance_logic.dart';
import '../../../core/state/app_controller.dart';
import '../../../core/widgets/motion_primitives.dart';

class SubjectAttendanceCard extends StatelessWidget {
  const SubjectAttendanceCard({
    super.key,
    required this.group,
    required this.overallAttended,
    required this.overallConducted,
    required this.onSimulateAttend,
    required this.onSimulateMiss,
    required this.onResetGroupSim,
  });

  final GroupedSubjectAttendance group;
  final int overallAttended;
  final int overallConducted;
  final ValueChanged<String> onSimulateAttend;
  final ValueChanged<String> onSimulateMiss;
  final ValueChanged<GroupedSubjectAttendance> onResetGroupSim;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final advice = getSubjectJointAdvice(
      group,
      overallAttended,
      overallConducted,
    );

    final palette = switch (advice.status) {
      JointSubjectStatus.eligible => tokens.completedStatus,
      JointSubjectStatus.barredSubject => tokens.urgentStatus,
      JointSubjectStatus.blockedOverall => tokens.dueSoonStatus,
      JointSubjectStatus.borderline => tokens.dueSoonStatus,
    };

    final singleSimKey = group.components.isNotEmpty
        ? group.components.first.simKey
        : group.groupKey;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: group.hasSimulation
              ? tokens.inkPrimary
              : tokens.surfaceBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Rounded-square percentage badge
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: palette.bg,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${group.percentage.round()}%',
                  style: app.fontStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                    tabularNums: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.displayName,
                      style: app.fontStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${group.codes.join(' + ')} • ${group.attended}/${group.conducted} HRS',
                      style: app.fontStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkMuted,
                        letterSpacing: 0.4,
                        tabularNums: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.bg,
                  borderRadius: BorderRadius.circular(9999),
                  border: Border.all(color: palette.border),
                ),
                child: Text(
                  advice.badgeLabel,
                  style: app.fontStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Clean progress bar with 75% marker
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final fillRatio = (group.percentage / 100.0).clamp(0.0, 1.0);
              return SizedBox(
                height: 10,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 6,
                      width: width,
                      decoration: BoxDecoration(
                        color: tokens.surfaceElevated,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: samayMotionCurve,
                      height: 6,
                      width: width * fillRatio,
                      decoration: BoxDecoration(
                        color: palette.text,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                    ),
                    Positioned(
                      left: width * (subjectEligibilityThreshold / 100.0),
                      child: Container(
                        width: 2,
                        height: 10,
                        color: tokens.inkPrimary.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (group.components.length > 1) ...[
            const SizedBox(height: 12),
            ...group.components.map(
              (comp) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surfaceElevated,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              comp.label,
                              style: app.fontStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            Text(
                              '${comp.effectiveAttended}/${comp.effectiveConducted} (${comp.percentage.toStringAsFixed(1)}%)',
                              style: app.fontStyle(
                                fontSize: 11,
                                color: tokens.inkSecondary,
                                tabularNums: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _SimButton(
                        icon: LucideIcons.plus,
                        label: 'Attend',
                        primary: true,
                        onTap: () => onSimulateAttend(comp.simKey),
                      ),
                      const SizedBox(width: 6),
                      _SimButton(
                        icon: LucideIcons.minus,
                        label: 'Skip',
                        primary: false,
                        onTap: () => onSimulateMiss(comp.simKey),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  advice.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: app.fontStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.text,
                  ),
                ),
              ),
              if (group.hasSimulation) ...[
                const SizedBox(width: 6),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => onResetGroupSim(group),
                  icon: Icon(
                    LucideIcons.rotateCcw,
                    size: 15,
                    color: tokens.inkPrimary,
                  ),
                ),
              ],
              if (group.components.length <= 1) ...[
                const SizedBox(width: 8),
                _SimButton(
                  icon: LucideIcons.plus,
                  label: 'Attend',
                  primary: true,
                  onTap: () => onSimulateAttend(singleSimKey),
                ),
                const SizedBox(width: 6),
                _SimButton(
                  icon: LucideIcons.minus,
                  label: 'Skip',
                  primary: false,
                  onTap: () => onSimulateMiss(singleSimKey),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SimButton extends StatelessWidget {
  const _SimButton({
    required this.icon,
    required this.label,
    required this.primary,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final fg = primary ? tokens.accentInk : tokens.inkPrimary;
    return MotionPressable(
      pressedScale: 0.93,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: primary ? tokens.accent : tokens.surface,
            borderRadius: BorderRadius.circular(9999),
            border: Border.all(
              color: primary ? tokens.accent : tokens.surfaceBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: fg),
              const SizedBox(width: 4),
              Text(
                label,
                style: app.fontStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
