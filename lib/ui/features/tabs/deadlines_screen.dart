import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/services/academic_service.dart' show sanitizeRemoteHttpUrl;
import '../../../domain/models/academic_models.dart';
import '../../../utils/time_utils.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/motion_primitives.dart';
import '../../core/widgets/progress_pie_chart.dart';
import '../../core/widgets/study_illustrations.dart';
import '../attendance/widgets/home_attendance_widget.dart';
import '../timetable/widgets/home_timetable_widget.dart';

const _monthShort = [
  'JAN',
  'FEB',
  'MAR',
  'APR',
  'MAY',
  'JUN',
  'JUL',
  'AUG',
  'SEP',
  'OCT',
  'NOV',
  'DEC',
];

const _weekdayShort = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

({String day, String month, String weekdayTime}) _dateTileParts(int ms) {
  final dt = DateTime.fromMillisecondsSinceEpoch(ms);
  final day = dt.day.toString().padLeft(2, '0');
  final month = _monthShort[(dt.month - 1).clamp(0, 11)];
  final wd = _weekdayShort[(dt.weekday - 1).clamp(0, 6)];
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return (day: day, month: month, weekdayTime: '$wd • $hh:$mm');
}

class DeadlinesScreen extends StatefulWidget {
  const DeadlinesScreen({super.key});

  @override
  State<DeadlinesScreen> createState() => _DeadlinesScreenState();
}

class _DeadlinesScreenState extends State<DeadlinesScreen> {
  String _selectedSubject = 'All';
  late int _nowMs;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _nowMs = DateTime.now().millisecondsSinceEpoch;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _nowMs = DateTime.now().millisecondsSinceEpoch);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  bool _canDeleteDeadline(AppController app, DeadlineItem d) {
    if (app.role == UserRole.admin) return true;
    if (app.role == UserRole.crFaculty &&
        app.profile.roomId != null &&
        d.roomId == app.profile.roomId) {
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final query = app.searchQuery.trim().toLowerCase();

    final hasGeneral = app.deadlines.any((d) => d.subject == 'General');
    final filterSubjects = [
      'All',
      ...{for (final s in app.classSubjects) s.subject},
      if (hasGeneral) 'General',
    ];
    if (!filterSubjects.contains(_selectedSubject)) {
      _selectedSubject = 'All';
    }

    final filtered = app.deadlines.where((d) {
      if (d.dueAt <= _nowMs) return false;
      if (_selectedSubject != 'All' && d.subject != _selectedSubject) {
        return false;
      }
      if (query.isNotEmpty) {
        final hay =
            '${d.title} ${d.subject} ${d.courseCode} ${d.type.wireValue}'
                .toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();

    final upcoming = filtered.where((d) => !d.completed).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    final completed = filtered.where((d) => d.completed).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    final urgentCount = upcoming
        .where(
          (d) =>
              getDeadlineUrgency(d.dueAt, false, _nowMs) ==
              DeadlineUrgency.urgent,
        )
        .length;
    final heroDeadline = upcoming.isNotEmpty ? upcoming.first : null;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const AppHeader(title: 'Deadlines'),
          Expanded(
            child: RefreshIndicator(
              onRefresh: app.refreshRemoteData,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 114),
                children: [
                  // Pill Filter Strip matching Image 3 selector pills
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: filterSubjects.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final subj = filterSubjects[idx];
                        final active = _selectedSubject == subj;
                        return InkWell(
                          onTap: () => setState(() => _selectedSubject = subj),
                          borderRadius: BorderRadius.circular(9999),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active ? tokens.accent : tokens.chipFill,
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(
                                color: active
                                    ? tokens.accent
                                    : tokens.chipBorder,
                              ),
                            ),
                            child: Text(
                              subj,
                              style: app.fontStyle(
                                fontSize: 12.5,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: active
                                    ? tokens.accentInk
                                    : tokens.inkBody,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Editorial Hero Banner inspired by Image 2 "TODAY'S THOUGHT"
                  MotionReveal(
                    child: _HeroNextUpCard(
                      deadline: heroDeadline,
                      nowMs: _nowMs,
                      canDelete: heroDeadline != null &&
                          _canDeleteDeadline(app, heroDeadline),
                      onOpenDetails: heroDeadline != null
                          ? () => _DeadlineDetailSheet.show(
                              context,
                              deadline: heroDeadline,
                              nowMs: _nowMs,
                              canDelete: _canDeleteDeadline(app, heroDeadline),
                              onToggle: () =>
                                  app.toggleDeadlineComplete(heroDeadline.id),
                              onDelete: () =>
                                  app.deleteDeadline(heroDeadline.id),
                            )
                          : null,
                      onDone: heroDeadline != null
                          ? () => app.toggleDeadlineComplete(heroDeadline.id)
                          : null,
                      onDelete: heroDeadline != null
                          ? () => app.deleteDeadline(heroDeadline.id)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 14),
                  MotionReveal(
                    delay: const Duration(milliseconds: 45),
                    child: ProgressPieChart(
                      completedCount: completed.length,
                      urgentCount: urgentCount,
                      totalCount: filtered.length,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const MotionReveal(
                    delay: Duration(milliseconds: 75),
                    child: HomeTimetableWidget(),
                  ),
                  const SizedBox(height: 12),
                  const MotionReveal(
                    delay: Duration(milliseconds: 90),
                    child: HomeAttendanceWidget(),
                  ),
                  const SizedBox(height: 18),
                  if (filtered.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: tokens.surfaceBorder),
                      ),
                      child: Column(
                        children: [
                          const CartoonBooksBuddy(size: 76),
                          const SizedBox(height: 10),
                          Text(
                            'No Deadlines',
                            style: app.fontStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Everything is clear for your active filter.',
                            style: app.fontStyle(
                              fontSize: 12.5,
                              color: tokens.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    if (upcoming.isNotEmpty) ...[
                      _SectionLabel(
                        title: 'UPCOMING • ${upcoming.length}',
                        app: app,
                      ),
                      const SizedBox(height: 10),
                      ...upcoming.map(
                        (d) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MinimalDeadlineRow(
                            deadline: d,
                            nowMs: _nowMs,
                            canDelete: _canDeleteDeadline(app, d),
                            onOpenDetails: () => _DeadlineDetailSheet.show(
                              context,
                              deadline: d,
                              nowMs: _nowMs,
                              canDelete: _canDeleteDeadline(app, d),
                              onToggle: () => app.toggleDeadlineComplete(d.id),
                              onDelete: () => app.deleteDeadline(d.id),
                            ),
                            onToggle: () => app.toggleDeadlineComplete(d.id),
                            onDelete: () => app.deleteDeadline(d.id),
                          ),
                        ),
                      ),
                    ],
                    if (completed.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _SectionLabel(
                        title: 'COMPLETED • ${completed.length}',
                        app: app,
                      ),
                      const SizedBox(height: 10),
                      ...completed.map(
                        (d) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MinimalDeadlineRow(
                            deadline: d,
                            nowMs: _nowMs,
                            canDelete: _canDeleteDeadline(app, d),
                            onOpenDetails: () => _DeadlineDetailSheet.show(
                              context,
                              deadline: d,
                              nowMs: _nowMs,
                              canDelete: _canDeleteDeadline(app, d),
                              onToggle: () => app.toggleDeadlineComplete(d.id),
                              onDelete: () => app.deleteDeadline(d.id),
                            ),
                            onToggle: () => app.toggleDeadlineComplete(d.id),
                            onDelete: () => app.deleteDeadline(d.id),
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.app});
  final String title;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        title,
        style: app.fontStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: app.tokens.inkMuted,
          letterSpacing: 1.25,
        ),
      ),
    );
  }
}

class _HeroNextUpCard extends StatelessWidget {
  const _HeroNextUpCard({
    required this.deadline,
    required this.nowMs,
    required this.canDelete,
    this.onOpenDetails,
    this.onDone,
    this.onDelete,
  });

  final DeadlineItem? deadline;
  final int nowMs;
  final bool canDelete;
  final VoidCallback? onOpenDetails;
  final VoidCallback? onDone;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final d = deadline;

    final heroTop = mixColors(tokens.heroBg, tokens.accent, 0.25);
    final heroMid = tokens.heroBg;
    final heroBottom = mixColors(tokens.heroBg, Colors.black, 0.20);

    final cardDecoration = BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [heroTop, heroMid, heroBottom],
      ),
      border: Border.all(color: tokens.heroBorder),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1C000000),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
    );

    if (d == null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Container(
          decoration: cardDecoration,
          child: Stack(
            children: [
              Positioned(
                top: -28,
                right: -24,
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ALL CAUGHT UP',
                            style: app.fontStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.heroSubtext,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Take a breather — no pending submissions right now.',
                            style: app.fontStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: tokens.heroText,
                              height: 1.25,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const CartoonStudyOwl(size: 72, invertedOnHero: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final urgency = getDeadlineUrgency(d.dueAt, d.completed, nowMs);
    final isUrgent = urgency == DeadlineUrgency.urgent;
    final doneBg = tokens.heroText;
    final doneInk = getContrastingTextColor(doneBg);

    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpenDetails,
          borderRadius: BorderRadius.circular(26),
          child: Ink(
            decoration: cardDecoration,
            child: Stack(
              children: [
                Positioned(
                  top: -36,
                  right: -26,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (isUrgent
                              ? const Color(0xFFB35339)
                              : const Color(0xFF2D5F43))
                          .withValues(alpha: 0.24),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              "TODAY'S FOCUS • ${d.courseCode}",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: app.fontStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.heroSubtext,
                                letterSpacing: 1.25,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.heroChipBg,
                              borderRadius: BorderRadius.circular(9999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.alarmClock,
                                  size: 12,
                                  color: isUrgent
                                      ? const Color(0xFFFF8F73)
                                      : tokens.heroText,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  formatCountdown(d.dueAt, nowMs),
                                  style: app.fontStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.heroText,
                                    tabularNums: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        d.title,
                        style: app.fontStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: tokens.heroText,
                          height: 1.2,
                          letterSpacing: -0.35,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${formatDueTimestamp(d.dueAt, nowMs)} • ${d.submissionMode}',
                        style: app.fontStyle(
                          fontSize: 12.5,
                          color: tokens.heroSubtext,
                        ),
                      ),
                      if (d.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          d.description.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: app.fontStyle(
                            fontSize: 12,
                            color: tokens.heroSubtext,
                            height: 1.35,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: doneBg,
                              foregroundColor: doneInk,
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: onDone,
                            icon: const Icon(LucideIcons.check, size: 15),
                            label: Text(
                              'Mark Done',
                              style: app.fontStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: doneInk,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.fileText,
                                  size: 13,
                                  color: tokens.heroSubtext,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Instructions',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: app.fontStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: tokens.heroSubtext,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (canDelete) ...[
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              onPressed: onDelete,
                              icon: const Icon(
                                LucideIcons.trash2,
                                size: 16,
                                color: Color(0xFFFF8F73),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MinimalDeadlineRow extends StatelessWidget {
  const _MinimalDeadlineRow({
    required this.deadline,
    required this.nowMs,
    required this.canDelete,
    required this.onOpenDetails,
    required this.onToggle,
    required this.onDelete,
  });

  final DeadlineItem deadline;
  final int nowMs;
  final bool canDelete;
  final VoidCallback onOpenDetails;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final urgency = getDeadlineUrgency(deadline.dueAt, deadline.completed, nowMs);
    final dateParts = _dateTileParts(deadline.dueAt);

    final palette = switch (urgency) {
      DeadlineUrgency.completed => tokens.completedStatus,
      DeadlineUrgency.urgent => tokens.urgentStatus,
      DeadlineUrgency.dueSoon => tokens.dueSoonStatus,
      DeadlineUrgency.normal => SemanticStatusToken(
        text: tokens.inkPrimary,
        bg: tokens.surfaceElevated,
        border: tokens.surfaceBorder,
      ),
    };

    return Material(
      color: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: tokens.surfaceBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenDetails,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Rounded-square Date Tile (from Image 2: "15 SEPT" / "18 SEP")
              Container(
                width: 52,
                height: 54,
                decoration: BoxDecoration(
                  color: palette.bg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      dateParts.day,
                      style: app.fontStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: urgency == DeadlineUrgency.normal
                            ? tokens.inkPrimary
                            : palette.text,
                        tabularNums: true,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      dateParts.month,
                      style: app.fontStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: urgency == DeadlineUrgency.normal
                            ? tokens.inkMuted
                            : palette.text,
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
                      deadline.title,
                      style: app
                          .fontStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: deadline.completed
                                ? tokens.inkMuted
                                : tokens.inkPrimary,
                          )
                          .copyWith(
                            decoration: deadline.completed
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${deadline.courseCode} • ${dateParts.weekdayTime} • ${deadline.submissionMode.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: app.fontStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.inkMuted,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.bg,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(color: palette.border),
                          ),
                          child: Text(
                            deadline.completed
                                ? 'Completed'
                                : formatCountdown(deadline.dueAt, nowMs),
                            style: app.fontStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: urgency == DeadlineUrgency.normal
                                  ? tokens.inkPrimary
                                  : palette.text,
                              tabularNums: true,
                            ),
                          ),
                        ),
                        if (deadline.description.trim().isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.fileText,
                                size: 11,
                                color: tokens.accentText,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                'Instructions',
                                style: app.fontStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.accentText,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (canDelete) ...[
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  onPressed: onDelete,
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 15,
                    color: tokens.urgentStatus.text,
                  ),
                ),
              ],
              const SizedBox(width: 4),
              // Circular toggle action button (Image 2 signature circular button)
              MotionPressable(
                pressedScale: 0.88,
                child: InkWell(
                  onTap: onToggle,
                  borderRadius: BorderRadius.circular(9999),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: samayMotionCurve,
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: deadline.completed
                          ? tokens.completedStatus.text
                          : tokens.accent,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      LucideIcons.check,
                      size: 16,
                      color: deadline.completed
                          ? getContrastingTextColor(tokens.completedStatus.text)
                          : tokens.accentInk,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeadlineDetailSheet extends StatelessWidget {
  const _DeadlineDetailSheet({
    required this.deadline,
    required this.nowMs,
    required this.canDelete,
    required this.onToggle,
    required this.onDelete,
  });

  final DeadlineItem deadline;
  final int nowMs;
  final bool canDelete;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  static Future<void> show(
    BuildContext context, {
    required DeadlineItem deadline,
    required int nowMs,
    required bool canDelete,
    required VoidCallback onToggle,
    required VoidCallback onDelete,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DeadlineDetailSheet(
        deadline: deadline,
        nowMs: nowMs,
        canDelete: canDelete,
        onToggle: onToggle,
        onDelete: onDelete,
      ),
    );
  }

  List<String> _extractUrls(String text) {
    final matches = RegExp(r'https?://[^\s<>"\)\]]+', caseSensitive: false)
        .allMatches(text);
    final urls = <String>[];
    for (final m in matches) {
      final safe = sanitizeRemoteHttpUrl(m.group(0));
      if (safe != null && !urls.contains(safe)) {
        urls.add(safe);
      }
    }
    return urls;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final urgency = getDeadlineUrgency(deadline.dueAt, deadline.completed, nowMs);
    final palette = switch (urgency) {
      DeadlineUrgency.completed => tokens.completedStatus,
      DeadlineUrgency.urgent => tokens.urgentStatus,
      DeadlineUrgency.dueSoon => tokens.dueSoonStatus,
      DeadlineUrgency.normal => SemanticStatusToken(
        text: tokens.accentText,
        bg: tokens.accentSoft,
        border: tokens.accentBorder,
      ),
    };
    final instructions = deadline.description.trim();
    final links = _extractUrls(instructions);

    return Container(
      margin: const EdgeInsets.only(top: 40),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: tokens.surfaceBorder),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tokens.surfaceBorder,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: palette.bg,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(color: palette.border),
                          ),
                          child: Text(
                            deadline.completed
                                ? 'Completed'
                                : formatCountdown(deadline.dueAt, nowMs),
                            style: app.fontStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: palette.text,
                              tabularNums: true,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.chipFill,
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Text(
                            '${deadline.type.wireValue} • ${deadline.postedBy.wireValue}',
                            style: app.fontStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: tokens.inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, color: tokens.inkSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${deadline.courseCode} • ${deadline.subject}',
                style: app.fontStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: tokens.accentText,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                deadline.title,
                style: app.fontStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: tokens.inkPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tokens.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tokens.surfaceBorder),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          LucideIcons.calendarClock,
                          size: 15,
                          color: tokens.inkSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            formatDueTimestamp(deadline.dueAt, nowMs),
                            style: app.fontStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: tokens.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.send,
                          size: 15,
                          color: tokens.inkSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Submission: ${deadline.submissionMode}',
                            style: app.fontStyle(
                              fontSize: 13,
                              color: tokens.inkSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'INSTRUCTIONS',
                style: app.fontStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.inkMuted,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: tokens.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: tokens.surfaceBorder),
                ),
                child: SelectableText(
                  instructions.isNotEmpty
                      ? instructions
                      : 'No additional instructions provided for this deadline.',
                  style: app.fontStyle(
                    fontSize: 14,
                    color: instructions.isNotEmpty
                        ? tokens.inkBody
                        : tokens.inkMuted,
                    height: 1.5,
                  ),
                ),
              ),
              if (links.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: links
                      .map(
                        (u) => ActionChip(
                          avatar: Icon(
                            LucideIcons.externalLink,
                            size: 14,
                            color: tokens.accentText,
                          ),
                          label: Text(
                            Uri.tryParse(u)?.host ?? 'Open Link',
                            style: app.fontStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: tokens.accentText,
                            ),
                          ),
                          onPressed: () => launchUrl(
                            Uri.parse(u),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: deadline.completed
                            ? tokens.completedStatus.text
                            : tokens.accent,
                        foregroundColor: deadline.completed
                            ? getContrastingTextColor(
                                tokens.completedStatus.text,
                              )
                            : tokens.accentInk,
                        minimumSize: const Size(0, 50),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        onToggle();
                      },
                      icon: Icon(
                        deadline.completed
                            ? LucideIcons.rotateCcw
                            : LucideIcons.check,
                        size: 16,
                      ),
                      label: Text(
                        deadline.completed ? 'Mark Pending' : 'Mark Completed',
                      ),
                    ),
                  ),
                  if (canDelete) ...[
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tokens.urgentStatus.text,
                        side: BorderSide(color: tokens.urgentStatus.border),
                        minimumSize: const Size(0, 50),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        onDelete();
                      },
                      icon: const Icon(LucideIcons.trash2, size: 15),
                      label: const Text('Delete'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
