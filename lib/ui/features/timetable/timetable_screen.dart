import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/academic_models.dart';
import '../../../domain/models/attendance_models.dart';
import '../../../domain/models/timetable_models.dart';
import '../../../utils/attendance_logic.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/study_illustrations.dart';

enum _TimetableViewMode {
  day('Day', LucideIcons.calendarClock),
  week('Week Grid', LucideIcons.table2),
  courses('Faculty & Courses', LucideIcons.bookOpen);

  const _TimetableViewMode(this.label, this.icon);
  final String label;
  final IconData icon;
}

class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  _TimetableViewMode _mode = _TimetableViewMode.day;
  late int _selectedDay; // 1=MON .. 6=SAT
  bool _loadingPreset = false;

  @override
  void initState() {
    super.initState();
    final wd = DateTime.now().weekday;
    _selectedDay = (wd >= 1 && wd <= 6) ? wd : 1;
    Future.microtask(() {
      if (!mounted) return;
      context.read<AppController>().refreshCachedAttendanceSnapshot();
    });
  }

  Future<void> _loadStarterPreset(AppController app) async {
    final targetRoom = app.profile.roomId ??
        (app.rooms.isNotEmpty ? app.rooms.first.id : null);
    if (targetRoom == null || targetRoom.isEmpty) {
      app.showToast('Join or create a Class Room first.', isSuccess: false);
      return;
    }
    setState(() => _loadingPreset = true);
    final err = await app.loadChristPresetIntoRoom(targetRoom);
    if (!mounted) return;
    setState(() => _loadingPreset = false);
    if (err != null) {
      app.showToast(err, isSuccess: false);
    } else {
      app.showToast('Loaded 1BTPHY E (Even Sem) timetable preset');
    }
  }

  void _openOfficialImage(BuildContext context, AppController app, String url) {
    final tokens = app.tokens;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: tokens.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Official Class Timetable',
                      style: app.fontStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(LucideIcons.x, color: tokens.inkSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: InteractiveViewer(
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Unable to load timetable image preview.',
                        style: app.fontStyle(color: tokens.inkSecondary),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final meta = app.effectiveTimetableMeta;
    final slots = app.timetableSlots;
    final attSnap = app.cachedAttendanceSnapshot;
    final room = app.rooms.cast<ClassRoom?>().firstWhere(
          (r) => r?.id == (meta.roomId.isNotEmpty ? meta.roomId : app.profile.roomId),
          orElse: () => null,
        );

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          SafeArea(
            child: Column(
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 14, 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => context.pop(),
                        icon: Icon(
                          LucideIcons.arrowLeft,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Class Timetable',
                              style: app.fontStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            Text(
                              [
                                if (room != null) room.roomName,
                                if (meta.semesterLabel.isNotEmpty)
                                  meta.semesterLabel,
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: app.fontStyle(
                                fontSize: 11.5,
                                color: tokens.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (meta.sourceImageUrl != null &&
                          meta.sourceImageUrl!.isNotEmpty)
                        IconButton(
                          tooltip: 'Official Sheet',
                          onPressed: () => _openOfficialImage(
                            context,
                            app,
                            meta.sourceImageUrl!,
                          ),
                          icon: Icon(
                            LucideIcons.image,
                            size: 19,
                            color: tokens.inkPrimary,
                          ),
                        ),
                      if (app.canPublish)
                        TextButton.icon(
                          onPressed: () => context.push('/admin'),
                          icon: Icon(
                            LucideIcons.pencil,
                            size: 14,
                            color: tokens.accentText,
                          ),
                          label: Text(
                            'Manage',
                            style: app.fontStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.accentText,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                if (!app.timetableSchemaReady)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: tokens.urgentStatus.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: tokens.urgentStatus.text.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.database,
                            size: 16,
                            color: tokens.urgentStatus.text,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Run upgrade_v28_timetable.sql in Supabase SQL Editor to enable live room sync.',
                              style: app.fontStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: tokens.urgentStatus.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Batch Filter + Pre-class Alert Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: ['ALL', ...meta.batches].map((b) {
                              final selected =
                                  app.preferredBatch.toUpperCase() ==
                                      b.toUpperCase();
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(
                                    b == 'ALL' ? 'All Batches' : 'Batch $b',
                                    style: app.fontStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? tokens.accentInk
                                          : tokens.inkPrimary,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: tokens.accent,
                                  backgroundColor: tokens.surface,
                                  onSelected: (_) => app.setPreferredBatch(b),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => app.setClassReminderEnabled(
                          !app.classReminderEnabled,
                        ),
                        borderRadius: BorderRadius.circular(9999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: app.classReminderEnabled
                                ? tokens.accentSoft
                                : tokens.surface,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(
                              color: app.classReminderEnabled
                                  ? tokens.accentBorder
                                  : tokens.surfaceBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                app.classReminderEnabled
                                    ? LucideIcons.bellRing
                                    : LucideIcons.bellOff,
                                size: 13,
                                color: app.classReminderEnabled
                                    ? tokens.accentText
                                    : tokens.inkMuted,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '10m Alert',
                                style: app.fontStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: app.classReminderEnabled
                                      ? tokens.accentText
                                      : tokens.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Mode Switcher Strip
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: _TimetableViewMode.values.map((m) {
                      final active = _mode == m;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: m == _TimetableViewMode.values.last ? 0 : 6,
                          ),
                          child: GestureDetector(
                            onTap: () => setState(() => _mode = m),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: active ? tokens.accent : tokens.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: active
                                      ? tokens.accent
                                      : tokens.surfaceBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    m.icon,
                                    size: 13.5,
                                    color: active
                                        ? tokens.accentInk
                                        : tokens.inkSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      m.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: app.fontStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: active
                                            ? tokens.accentInk
                                            : tokens.inkBody,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 10),

                // Content Body
                Expanded(
                  child: slots.isEmpty
                      ? _buildEmptyState(app, tokens)
                      : switch (_mode) {
                          _TimetableViewMode.day =>
                            _buildDayAgenda(app, tokens, meta, slots, attSnap),
                          _TimetableViewMode.week =>
                            _buildWeekGrid(app, tokens, meta, slots),
                          _TimetableViewMode.courses =>
                            _buildCoursesDirectory(app, tokens, slots, attSnap),
                        },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(AppController app, AppThemeTokens tokens) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: tokens.surfaceBorder),
          ),
          child: Column(
            children: [
              const CartoonBooksBuddy(size: 80),
              const SizedBox(height: 12),
              Text(
                'No Timetable Added Yet',
                style: app.fontStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: tokens.inkPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                app.canPublish
                    ? 'Add your room’s Mon–Sat periods, split lab batches (E1 / E2), and faculty details—or load the sample CHRIST 1BTPHY E schedule to test right away.'
                    : 'Your CR or Faculty hasn’t published the room’s weekly timetable yet.',
                textAlign: TextAlign.center,
                style: app.fontStyle(fontSize: 13, color: tokens.inkSecondary),
              ),
              if (app.canPublish) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed:
                      _loadingPreset ? null : () => _loadStarterPreset(app),
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.accent,
                    foregroundColor: tokens.accentInk,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _loadingPreset
                      ? SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: tokens.accentInk,
                          ),
                        )
                      : const Icon(LucideIcons.sparkles, size: 16),
                  label: Text(
                    _loadingPreset
                        ? 'Loading...'
                        : 'Load Sample (1BTPHY E • Even Sem)',
                    style: app.fontStyle(
                      fontWeight: FontWeight.w700,
                      color: tokens.accentInk,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => context.push('/admin'),
                  child: Text(
                    'Open Timetable Studio',
                    style: app.fontStyle(
                      fontWeight: FontWeight.w600,
                      color: tokens.inkPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDayAgenda(
    AppController app,
    AppThemeTokens tokens,
    RoomTimetableMeta meta,
    List<TimetableSlot> allSlots,
    AttendanceSnapshot? attSnap,
  ) {
    final now = DateTime.now();
    final daySlots = TimetableScheduleHelper.slotsForDay(
      allSlots,
      dayOfWeek: _selectedDay,
      selectedBatch: app.preferredBatch,
    );

    // Deadlines falling on the selected weekday within upcoming 7 days
    final upcomingWeekDeadlines = app.deadlines.where((d) {
      if (d.completed) return false;
      final dt = DateTime.fromMillisecondsSinceEpoch(d.dueAt);
      final diff = dt.difference(now).inDays;
      return dt.weekday == _selectedDay && diff >= 0 && diff <= 7;
    }).toList();

    final lunchEntry = meta.orderedEntries
        .cast<TimetablePeriodDef?>()
        .firstWhere((p) => p?.isBreak == true, orElse: () => null);

    return Column(
      children: [
        // Mon–Sat Selector
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: List.generate(6, (idx) {
              final day = idx + 1;
              final active = _selectedDay == day;
              final isToday = now.weekday == day;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: idx == 5 ? 0 : 6),
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedDay = day),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: active ? tokens.accent : tokens.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: active
                              ? tokens.accent
                              : (isToday
                                  ? tokens.accentBorder
                                  : tokens.surfaceBorder),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            TimetableScheduleHelper.dayNamesShort[idx],
                            style: app.fontStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? tokens.accentInk
                                  : tokens.inkPrimary,
                            ),
                          ),
                          if (isToday)
                            Container(
                              margin: const EdgeInsets.only(top: 3),
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: active ? tokens.accentInk : tokens.accent,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => app.refreshTimetable(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
              children: [
                if (meta.classTeacher.isNotEmpty ||
                    meta.defaultRoomNo.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: tokens.surfaceBorder),
                    ),
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        if (meta.classTeacher.isNotEmpty)
                          _MetaInline(
                            app: app,
                            icon: LucideIcons.userCheck,
                            label: 'Class Teacher: ${meta.classTeacher}',
                          ),
                        if (meta.defaultRoomNo.isNotEmpty)
                          _MetaInline(
                            app: app,
                            icon: LucideIcons.mapPin,
                            label: 'Room: ${meta.defaultRoomNo}',
                          ),
                      ],
                    ),
                  ),
                if (daySlots.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: tokens.surfaceBorder),
                    ),
                    child: Text(
                      'No classes scheduled for ${TimetableScheduleHelper.dayNamesFull[_selectedDay - 1]} (${app.preferredBatch == 'ALL' ? 'All Batches' : 'Batch ${app.preferredBatch}'}).',
                      textAlign: TextAlign.center,
                      style: app.fontStyle(color: tokens.inkSecondary),
                    ),
                  )
                else ...[
                  ..._buildTimelineWithLunch(
                    app,
                    tokens,
                    meta,
                    daySlots,
                    lunchEntry,
                    attSnap,
                    isToday: now.weekday == _selectedDay,
                  ),
                ],
                if (upcomingWeekDeadlines.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Deadlines Due on ${TimetableScheduleHelper.dayNamesFull[_selectedDay - 1]}',
                    style: app.fontStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: tokens.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...upcomingWeekDeadlines.map(
                    (d) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: tokens.urgentStatus.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: tokens.urgentStatus.text.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.clockAlert,
                            size: 16,
                            color: tokens.urgentStatus.text,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${d.courseCode} • ${d.title}',
                              style: app.fontStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.urgentStatus.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildTimelineWithLunch(
    AppController app,
    AppThemeTokens tokens,
    RoomTimetableMeta meta,
    List<TimetableSlot> daySlots,
    TimetablePeriodDef? lunchEntry,
    AttendanceSnapshot? attSnap, {
    required bool isToday,
  }) {
    final now = DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;
    final widgets = <Widget>[];
    var insertedLunch = false;

    for (final slot in daySlots) {
      final timing = TimetableScheduleHelper.slotTiming(meta, slot);
      if (lunchEntry != null &&
          !insertedLunch &&
          timing.startMinutes >= lunchEntry.startMinutes) {
        insertedLunch = true;
        widgets.add(_buildLunchDivider(app, tokens, lunchEntry));
      }

      final isLive = isToday &&
          !slot.isCancelled &&
          nowMinutes >= timing.startMinutes &&
          nowMinutes < timing.endMinutes;
      final att = TimetableScheduleHelper.findAttendanceMatch(
        slot.courseCode,
        attSnap,
      );

      widgets.add(
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: slot.isCancelled
                ? tokens.surfaceElevated
                : (isLive ? tokens.accentSoft : tokens.surface),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isLive ? tokens.accent : tokens.surfaceBorder,
              width: isLive ? 1.6 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 78,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot.periodSpan > 1
                          ? 'P${slot.startPeriod}–P${slot.endPeriod}'
                          : 'Period ${slot.startPeriod}',
                      style: app.fontStyle(
                        mono: true,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isLive ? tokens.accentText : tokens.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timing.formattedRange.replaceAll(' – ', '\n'),
                      style: app.fontStyle(
                        fontSize: 10.5,
                        color: tokens.inkSecondary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (slot.courseCode.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: slot.slotKind == TimetableSlotKind.lab
                                  ? tokens.accent
                                  : tokens.surfaceElevated,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              slot.courseCode,
                              style: app.fontStyle(
                                mono: true,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: slot.slotKind == TimetableSlotKind.lab
                                    ? tokens.accentInk
                                    : tokens.inkPrimary,
                              ),
                            ),
                          ),
                        if (slot.batch != 'ALL')
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.accentSoft,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: tokens.accentBorder),
                            ),
                            child: Text(
                              'Batch ${slot.batch}',
                              style: app.fontStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: tokens.accentText,
                              ),
                            ),
                          ),
                        if (slot.slotKind == TimetableSlotKind.lab)
                          Text(
                            '${slot.periodSpan}h Lab',
                            style: app.fontStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.accentText,
                            ),
                          ),
                        if (slot.isCancelled)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.urgentStatus.bg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'CANCELLED',
                              style: app.fontStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: tokens.urgentStatus.text,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      slot.displayTitle,
                      style: app.fontStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkPrimary,
                      ).copyWith(
                        decoration: slot.isCancelled
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    if (slot.facultyName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        slot.facultyName,
                        style: app.fontStyle(
                          fontSize: 12,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                    if (slot.notes.isNotEmpty ||
                        slot.effectiveRoom(meta).isNotEmpty ||
                        att != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (slot.effectiveRoom(meta).isNotEmpty)
                            _TagPill(
                              app: app,
                              text: slot.effectiveRoom(meta),
                              bg: tokens.surfaceElevated,
                              fg: tokens.inkSecondary,
                            ),
                          if (slot.notes.isNotEmpty)
                            _TagPill(
                              app: app,
                              text: slot.notes,
                              bg: tokens.surfaceElevated,
                              fg: tokens.inkPrimary,
                            ),
                          if (att != null) _attendanceTag(app, tokens, att),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (lunchEntry != null && !insertedLunch && daySlots.length >= 3) {
      widgets.add(_buildLunchDivider(app, tokens, lunchEntry));
    }
    return widgets;
  }

  Widget _attendanceTag(
    AppController app,
    AppThemeTokens tokens,
    SubjectAttendance att,
  ) {
    final metrics = getThresholdMetrics(
      att.attended,
      att.conducted,
      subjectEligibilityThreshold,
    );
    return _TagPill(
      app: app,
      text: metrics.eligible
          ? 'CUE ${att.percentage.toStringAsFixed(0)}% (+${metrics.classesCanSkip} skip buffer)'
          : 'CUE ${att.percentage.toStringAsFixed(0)}% (Attend +${metrics.classesToAttend})',
      bg: metrics.eligible ? tokens.completedStatus.bg : tokens.urgentStatus.bg,
      fg: metrics.eligible
          ? tokens.completedStatus.text
          : tokens.urgentStatus.text,
    );
  }

  Widget _buildLunchDivider(
    AppController app,
    AppThemeTokens tokens,
    TimetablePeriodDef lunch,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: tokens.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.surfaceBorder),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.utensils, size: 14, color: tokens.inkSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${lunch.label} • ${lunch.formattedRange}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: app.fontStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: tokens.inkSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekGrid(
    AppController app,
    AppThemeTokens tokens,
    RoomTimetableMeta meta,
    List<TimetableSlot> slots,
  ) {
    final entries = meta.orderedEntries;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tokens.surfaceBorder),
          ),
          child: Table(
            border: TableBorder.all(
              color: tokens.surfaceBorder,
              width: 1,
            ),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            columnWidths: {
              0: const FixedColumnWidth(68),
              for (var i = 0; i < entries.length; i++)
                i + 1: FixedColumnWidth(entries[i].isBreak ? 44 : 136),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(color: tokens.accentSoft),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      'DAY',
                      textAlign: TextAlign.center,
                      style: app.fontStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: tokens.accentText,
                      ),
                    ),
                  ),
                  ...entries.map(
                    (e) => Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Text(
                            e.isBreak ? 'LUNCH' : e.label.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: app.fontStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: tokens.accentText,
                            ),
                          ),
                          if (!e.isBreak)
                            Text(
                              e.formattedRange,
                              textAlign: TextAlign.center,
                              style: app.fontStyle(
                                fontSize: 9,
                                color: tokens.inkSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              for (var day = 1; day <= 6; day++)
                TableRow(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 6,
                      ),
                      color: tokens.surfaceElevated,
                      child: Text(
                        TimetableScheduleHelper.dayNamesShort[day - 1],
                        textAlign: TextAlign.center,
                        style: app.fontStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                    ),
                    ...entries.map((entry) {
                      if (entry.isBreak) {
                        return Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          color: tokens.surfaceElevated.withValues(alpha: 0.6),
                          child: const Center(
                            child: Icon(LucideIcons.utensils, size: 12),
                          ),
                        );
                      }
                      final matches = slots
                          .where(
                            (s) =>
                                s.dayOfWeek == day &&
                                s.coversPeriod(entry.periodNumber) &&
                                s.matchesBatch(app.preferredBatch),
                          )
                          .toList();
                      if (matches.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            '—',
                            textAlign: TextAlign.center,
                            style: app.fontStyle(
                              fontSize: 11,
                              color: tokens.inkMuted,
                            ),
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: matches.map((s) {
                            return Container(
                              width: double.infinity,
                              margin: EdgeInsets.only(
                                bottom: s == matches.last ? 0 : 4,
                              ),
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: s.slotKind == TimetableSlotKind.lab
                                    ? tokens.accentSoft
                                    : tokens.surfaceElevated,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (s.courseCode.isNotEmpty)
                                        Flexible(
                                          child: Text(
                                            s.courseCode,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: app.fontStyle(
                                              mono: true,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: tokens.accentText,
                                            ),
                                          ),
                                        ),
                                      if (s.batch != 'ALL') ...[
                                        const SizedBox(width: 4),
                                        Text(
                                          s.batch,
                                          style: app.fontStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            color: tokens.inkPrimary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    s.displayTitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: app.fontStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.inkPrimary,
                                    ),
                                  ),
                                  if (s.facultyName.isNotEmpty)
                                    Text(
                                      s.facultyName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: app.fontStyle(
                                        fontSize: 9,
                                        color: tokens.inkSecondary,
                                      ),
                                    ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      );
                    }),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCoursesDirectory(
    AppController app,
    AppThemeTokens tokens,
    List<TimetableSlot> slots,
    AttendanceSnapshot? attSnap,
  ) {
    final courses = TimetableScheduleHelper.summarizeCourses(slots);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: courses.length,
      itemBuilder: (context, index) {
        final c = courses[index];
        final att = TimetableScheduleHelper.findAttendanceMatch(
          c.courseCode,
          attSnap,
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tokens.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.accentSoft,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      c.courseCode,
                      style: app.fontStyle(
                        mono: true,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: tokens.accentText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      c.courseName,
                      style: app.fontStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '${c.totalHours}h / wk',
                    style: app.fontStyle(
                      mono: true,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: tokens.inkSecondary,
                    ),
                  ),
                ],
              ),
              if (c.faculties.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Faculty: ${c.faculties.join(' • ')}',
                  style: app.fontStyle(
                    fontSize: 12,
                    color: tokens.inkSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (c.weeklyLectureHours > 0)
                    _TagPill(
                      app: app,
                      text: '${c.weeklyLectureHours}h Lecture',
                      bg: tokens.surfaceElevated,
                      fg: tokens.inkPrimary,
                    ),
                  if (c.weeklyLabHours > 0)
                    _TagPill(
                      app: app,
                      text: '${c.weeklyLabHours}h Lab',
                      bg: tokens.accentSoft,
                      fg: tokens.accentText,
                    ),
                  if (att != null) _attendanceTag(app, tokens, att),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MetaInline extends StatelessWidget {
  const _MetaInline({
    required this.app,
    required this.icon,
    required this.label,
  });

  final AppController app;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: tokens.inkSecondary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: app.fontStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: tokens.inkPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: app.fontStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
