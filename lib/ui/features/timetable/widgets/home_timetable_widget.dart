import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/attendance_models.dart';
import '../../../../domain/models/timetable_models.dart';
import '../../../../utils/attendance_logic.dart';
import '../../../core/state/app_controller.dart';
import '../../../core/widgets/motion_primitives.dart';

class HomeTimetableWidget extends StatefulWidget {
  const HomeTimetableWidget({super.key});

  @override
  State<HomeTimetableWidget> createState() => _HomeTimetableWidgetState();
}

class _HomeTimetableWidgetState extends State<HomeTimetableWidget> {
  String? _loadedUid;

  void _ensureAttendanceLoaded(AppController app) {
    final uid = app.session?.user.id ?? app.profile.id;
    if (_loadedUid == uid) return;
    _loadedUid = uid;
    if (app.cachedAttendanceSnapshot == null) {
      Future.microtask(() => app.refreshCachedAttendanceSnapshot());
    }
  }

  Future<void> _pickBatch(
    BuildContext context,
    AppController app,
    RoomTimetableMeta meta,
  ) async {
    final tokens = app.tokens;
    final options = ['ALL', ...meta.batches];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Select Your Lab Batch',
              style: app.fontStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: tokens.inkPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Filters split lab periods (e.g. Batch E1 vs E2) across Samay.',
              style: app.fontStyle(fontSize: 12.5, color: tokens.inkSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: options.map((b) {
                final selected =
                    app.preferredBatch.toUpperCase() == b.toUpperCase();
                return ChoiceChip(
                  label: Text(
                    b == 'ALL' ? 'All Batches' : 'Batch $b',
                    style: app.fontStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? tokens.accentInk : tokens.inkPrimary,
                    ),
                  ),
                  selected: selected,
                  selectedColor: tokens.accent,
                  backgroundColor: tokens.surfaceElevated,
                  onSelected: (_) {
                    app.setPreferredBatch(b);
                    Navigator.of(ctx).pop();
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    _ensureAttendanceLoaded(app);
    final tokens = app.tokens;
    final meta = app.effectiveTimetableMeta;
    final slots = app.timetableSlots;

    if (slots.isEmpty) {
      return MotionPressable(
        pressedScale: 0.98,
        child: InkWell(
          onTap: () => context.push('/timetable'),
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
                        LucideIcons.calendarDays,
                        size: 18,
                        color: tokens.inkPrimary,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'WEEK',
                        style: app.fontStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkMuted,
                          letterSpacing: 0.6,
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
                        'Class Timetable',
                        style: app.fontStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        app.canPublish
                            ? 'ADD MON–SAT SCHEDULE & LAB BATCHES'
                            : 'VIEW WEEKLY SCHEDULE & LAB BATCHES',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: app.fontStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: tokens.inkMuted,
                          letterSpacing: 0.5,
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

    final live = TimetableScheduleHelper.resolveLiveStatus(
      now: DateTime.now(),
      meta: meta,
      slots: slots,
      selectedBatch: app.preferredBatch,
    );
    final activeSlot = live.currentSlot ?? live.nextSlot;
    final isNow = live.currentSlot != null;

    SubjectAttendance? attMatch;
    if (activeSlot != null) {
      attMatch = TimetableScheduleHelper.findAttendanceMatch(
        activeSlot.courseCode,
        app.cachedAttendanceSnapshot,
      );
    }

    final timing = activeSlot != null
        ? TimetableScheduleHelper.slotTiming(meta, activeSlot)
        : null;

    final statusLabel = isNow
        ? 'NOW IN CLASS • ${live.minutesRemaining ?? 0}M LEFT'
        : (live.isLunchBreak
            ? 'LUNCH BREAK • NEXT ${live.nextSlotDayLabel.toUpperCase()}'
            : (live.minutesUntilNext != null
                ? 'NEXT IN ${live.minutesUntilNext}M'
                : 'UPCOMING • ${live.nextSlotDayLabel.toUpperCase()}'));

    return MotionPressable(
      pressedScale: 0.985,
      child: InkWell(
        onTap: () => context.push('/timetable'),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isNow ? tokens.accentBorder : tokens.surfaceBorder,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x07000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isNow ? tokens.accent : tokens.accentSoft,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                    child: Text(
                      statusLabel,
                      style: app.fontStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: isNow ? tokens.accentInk : tokens.accentText,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (meta.batches.isNotEmpty)
                    GestureDetector(
                      onTap: () => _pickBatch(context, app, meta),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.surfaceElevated,
                          borderRadius: BorderRadius.circular(9999),
                          border: Border.all(color: tokens.surfaceBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              app.preferredBatch == 'ALL'
                                  ? 'All Batches'
                                  : 'Batch ${app.preferredBatch}',
                              style: app.fontStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              LucideIcons.chevronDown,
                              size: 12,
                              color: tokens.inkSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (activeSlot != null)
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: activeSlot.slotKind == TimetableSlotKind.lab
                            ? tokens.accentSoft
                            : tokens.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        activeSlot.courseCode.isNotEmpty
                            ? activeSlot.courseCode
                            : activeSlot.slotKind.displayLabel.toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: app.fontStyle(
                          mono: true,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: activeSlot.slotKind == TimetableSlotKind.lab
                              ? tokens.accentText
                              : tokens.inkPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeSlot.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: app.fontStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (timing != null) timing.formattedRange,
                              if (activeSlot.facultyName.isNotEmpty)
                                activeSlot.facultyName,
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: app.fontStyle(
                              fontSize: 11.5,
                              color: tokens.inkSecondary,
                            ),
                          ),
                          if (attMatch != null ||
                              activeSlot.effectiveRoom(meta).isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (activeSlot.effectiveRoom(meta).isNotEmpty)
                                  _MiniChip(
                                    app: app,
                                    text: activeSlot.effectiveRoom(meta),
                                    bg: tokens.surfaceElevated,
                                    fg: tokens.inkSecondary,
                                  ),
                                if (attMatch != null)
                                  _buildAttendanceChip(app, attMatch),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: tokens.inkMuted,
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Classes finished — tap to view full Mon–Sat timetable',
                        style: app.fontStyle(
                          fontSize: 13,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ),
                    Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: tokens.inkMuted,
                    ),
                  ],
                ),
              if (isNow) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(9999),
                  child: LinearProgressIndicator(
                    value: live.currentProgress,
                    minHeight: 5,
                    backgroundColor: tokens.surfaceElevated,
                    valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttendanceChip(AppController app, SubjectAttendance att) {
    final tokens = app.tokens;
    final metrics = getThresholdMetrics(
      att.attended,
      att.conducted,
      subjectEligibilityThreshold,
    );
    final label = metrics.eligible
        ? '${att.percentage.toStringAsFixed(0)}% • Can skip ${metrics.classesCanSkip}'
        : '${att.percentage.toStringAsFixed(0)}% • Attend +${metrics.classesToAttend}';
    return _MiniChip(
      app: app,
      text: label,
      bg: metrics.eligible
          ? tokens.completedStatus.bg
          : tokens.urgentStatus.bg,
      fg: metrics.eligible
          ? tokens.completedStatus.text
          : tokens.urgentStatus.text,
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.app,
    required this.text,
    required this.bg,
    required this.fg,
  });

  final AppController app;
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: app.fontStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
