import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/attendance_models.dart';
import '../../../../utils/attendance_logic.dart';
import '../../../core/state/app_controller.dart';
import '../../../core/widgets/motion_primitives.dart';

class HomeAttendanceWidget extends StatefulWidget {
  const HomeAttendanceWidget({super.key});

  @override
  State<HomeAttendanceWidget> createState() => _HomeAttendanceWidgetState();
}

class _HomeAttendanceWidgetState extends State<HomeAttendanceWidget> {
  AttendanceSnapshot? _snapshot;
  String? _loadedUid;

  void _ensureLoaded(AppController app) {
    final uid = app.session?.user.id ?? app.profile.id;
    if (_loadedUid == uid) return;
    _loadedUid = uid;
    Future.microtask(() async {
      final snap = await app.attendanceCache.readAttendanceSnapshot(uid);
      if (mounted && _loadedUid == uid) {
        setState(() => _snapshot = snap);
      }
    });
  }

  Future<void> _openAttendance(AppController app) async {
    await context.push('/attendance');
    final uid = app.session?.user.id ?? app.profile.id;
    final snap = await app.attendanceCache.readAttendanceSnapshot(uid);
    if (mounted) {
      setState(() => _snapshot = snap);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    _ensureLoaded(app);
    final tokens = app.tokens;
    final snap = _snapshot;

    if (snap == null) {
      return MotionPressable(
        pressedScale: 0.98,
        child: InkWell(
          onTap: () => _openAttendance(app),
          borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: tokens.surfaceBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x07000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // Rounded square icon tile (Image 2 signature 52x52 badge)
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: tokens.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      LucideIcons.graduationCap,
                      size: 18,
                      color: tokens.inkPrimary,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'CUE',
                      style: app.fontStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkMuted,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Connect Attendance',
                      style: app.fontStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'CUE PORTAL • LIVE ELIGIBILITY',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: app.fontStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.inkMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Circular black arrow CTA button (from Image 2)
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: tokens.accent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  LucideIcons.arrowRight,
                  size: 18,
                  color: tokens.accentInk,
                ),
              ),
            ],
          ),
        ),
        ),
      );
    }

    final grouped = groupSubjectsIntoAggregates(snap.subjects);
    final summary = evaluateExamEligibility(
      grouped,
      snap.overallAttended,
      snap.overallConducted,
    );
    final palette = !summary.overallEligible
        ? tokens.urgentStatus
        : summary.allSubjectsEligible
        ? tokens.completedStatus
        : tokens.dueSoonStatus;

    return MotionPressable(
      pressedScale: 0.98,
      child: InkWell(
        onTap: () => _openAttendance(app),
        borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: tokens.surfaceBorder),
          boxShadow: const [
            BoxShadow(
              color: Color(0x07000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Rounded square percentage tile matching Image 2 "18 SEP" card
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: palette.bg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${snap.overallPercentage.round()}%',
                    style: app.fontStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.text,
                      tabularNums: true,
                    ),
                  ),
                  Text(
                    'ATTD',
                    style: app.fontStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: palette.text,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Attendance',
                    style: app.fontStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${snap.overallAttended}/${snap.overallConducted} HRS • ${summary.statusHeadline.toUpperCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: app.fontStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.inkMuted,
                      letterSpacing: 0.5,
                      tabularNums: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: tokens.accent,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                LucideIcons.arrowRight,
                size: 18,
                color: tokens.accentInk,
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
