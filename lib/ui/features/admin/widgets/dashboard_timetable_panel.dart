import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/academic_models.dart';
import '../../../../domain/models/timetable_models.dart';
import '../../../core/state/app_controller.dart';

class DashboardTimetablePanel extends StatefulWidget {
  const DashboardTimetablePanel({
    super.key,
    required this.isAdmin,
    required this.onFeedback,
  });

  final bool isAdmin;
  final void Function({required bool isError, required String text}) onFeedback;

  @override
  State<DashboardTimetablePanel> createState() =>
      _DashboardTimetablePanelState();
}

class _DashboardTimetablePanelState extends State<DashboardTimetablePanel> {
  String? _roomId;
  int _day = 1;
  bool _busy = false;
  final Set<String> _fetchedRooms = {};

  String? _resolveRoomId(AppController app) {
    if (!widget.isAdmin && app.profile.roomId != null) {
      return app.profile.roomId;
    }
    if (_roomId != null && app.rooms.any((r) => r.id == _roomId)) {
      return _roomId;
    }
    return app.profile.roomId ??
        (app.rooms.isNotEmpty ? app.rooms.first.id : null);
  }

  void _ensureRoomLoaded(AppController app, String roomId) {
    if (_fetchedRooms.contains(roomId)) return;
    _fetchedRooms.add(roomId);
    if (app.session != null && app.timetableMetaForRoom(roomId) == null) {
      Future.microtask(() => app.refreshTimetable(roomId: roomId));
    }
  }

  Future<void> _switchRoom(AppController app, String nextRoomId) async {
    setState(() => _roomId = nextRoomId);
    _fetchedRooms.add(nextRoomId);
    await app.refreshTimetable(roomId: nextRoomId);
  }

  Future<String?> _pickClockTime(BuildContext ctx, String currentHhMm) async {
    final parts = currentHhMm.trim().split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 9;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    final picked = await showTimePicker(
      context: ctx,
      initialTime: TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59)),
    );
    if (picked == null) return null;
    return '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _openMetaEditor(
    AppController app,
    RoomTimetableMeta meta,
    ClassRoom? room,
  ) async {
    final tokens = app.tokens;
    final semCtrl = TextEditingController(text: meta.semesterLabel);
    final deptCtrl = TextEditingController(
      text: meta.departmentName.isNotEmpty
          ? meta.departmentName
          : (room?.institutionLine ?? ''),
    );
    final teacherCtrl = TextEditingController(text: meta.classTeacher);
    final roomCtrl = TextEditingController(text: meta.defaultRoomNo);
    final batchesCtrl = TextEditingController(text: meta.batches.join(', '));
    final imgCtrl = TextEditingController(text: meta.sourceImageUrl ?? '');

    var workingDays = List<int>.from(meta.normalizedWorkingDays);
    var entries = List<TimetablePeriodDef>.from(meta.orderedEntries);

    final saved = await showDialog<RoomTimetableMeta>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final validationError = RoomTimetableMeta.validateEntries(entries);
          return AlertDialog(
          backgroundColor: tokens.surface,
          title: Text(
            'Schedule Structure & Bell Timings',
            style: app.fontStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: tokens.inkPrimary,
            ),
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: semCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Academic Term / Semester',
                      hintText: 'e.g. 2026-27 (Sem II)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: deptCtrl,
                    decoration: const InputDecoration(
                      labelText: 'University / Department',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: teacherCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Class Teacher / Coordinator',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: roomCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Default Classroom No',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: batchesCtrl,
                    decoration: InputDecoration(
                      labelText: 'Lab Batches (comma separated)',
                      helperText: (room?.section.isNotEmpty ?? false)
                          ? 'Batches inside Section ${room!.section} (e.g., ${room.defaultBatchesFromSection.join(", ")})'
                          : 'Used when labs split the class (e.g., E1, E2)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: imgCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Official Timetable Image URL (Optional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Working Days',
                          style: app.fontStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => setModalState(
                          () => workingDays = [1, 2, 3, 4, 5],
                        ),
                        child: const Text('Mon–Fri'),
                      ),
                      TextButton(
                        onPressed: () => setModalState(
                          () => workingDays = [1, 2, 3, 4, 5, 6],
                        ),
                        child: const Text('Mon–Sat'),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(6, (idx) {
                      final d = idx + 1;
                      final selected = workingDays.contains(d);
                      return FilterChip(
                        label: Text(TimetableScheduleHelper.dayNamesShort[idx]),
                        selected: selected,
                        onSelected: (v) {
                          setModalState(() {
                            if (v && !workingDays.contains(d)) {
                              workingDays = [...workingDays, d]..sort();
                            } else if (!v && workingDays.length > 1) {
                              workingDays = workingDays
                                  .where((item) => item != d)
                                  .toList();
                            }
                          });
                        },
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Periods & Breaks (${entries.where((e) => !e.isBreak).length} periods)',
                          style: app.fontStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          final tempMeta = meta.copyWith(
                            periodDefinitions: entries,
                          );
                          if (tempMeta.teachingPeriods.length >= 16) return;
                          setModalState(() {
                            entries = tempMeta.withAddedPeriod().orderedEntries;
                          });
                        },
                        icon: const Icon(LucideIcons.plus, size: 13),
                        label: const Text('Period'),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () {
                          final tempMeta = meta.copyWith(
                            periodDefinitions: entries,
                          );
                          setModalState(() {
                            entries = tempMeta
                                .withAddedBreak(
                                  label: 'Break',
                                  startTime: '10:50',
                                  endTime: '11:05',
                                )
                                .orderedEntries;
                          });
                        },
                        icon: const Icon(LucideIcons.coffee, size: 13),
                        label: const Text('Break'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...entries.asMap().entries.map((mapEntry) {
                    final idx = mapEntry.key;
                    final def = mapEntry.value;
                    final teachingCount =
                        entries.where((e) => !e.isBreak).length;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: def.isBreak
                            ? tokens.accentSoft
                            : tokens.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 82,
                            child: Text(
                              def.isBreak
                                  ? def.label
                                  : 'P${def.periodNumber}',
                              style: app.fontStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: def.isBreak
                                    ? tokens.accentText
                                    : tokens.inkPrimary,
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await _pickClockTime(
                                  ctx,
                                  def.startTime,
                                );
                                if (picked != null) {
                                  setModalState(() {
                                    entries[idx] = def.copyWith(
                                      startTime: picked,
                                    );
                                    entries = RoomTimetableMeta
                                        .rebuildSortedEntries(entries);
                                  });
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: tokens.surfaceBorder,
                                  ),
                                ),
                                child: Text(
                                  TimetablePeriodDef.format12Hour(
                                    def.startTime,
                                  ),
                                  textAlign: TextAlign.center,
                                  style: app.fontStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '–',
                              style: app.fontStyle(fontSize: 12),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await _pickClockTime(
                                  ctx,
                                  def.endTime,
                                );
                                if (picked != null) {
                                  setModalState(() {
                                    entries[idx] = def.copyWith(
                                      endTime: picked,
                                    );
                                    entries = RoomTimetableMeta
                                        .rebuildSortedEntries(entries);
                                  });
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: tokens.surfaceBorder,
                                  ),
                                ),
                                child: Text(
                                  TimetablePeriodDef.format12Hour(def.endTime),
                                  textAlign: TextAlign.center,
                                  style: app.fontStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ),
                          if (def.isBreak || teachingCount > 1)
                            IconButton(
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                setModalState(() {
                                  entries = meta
                                      .copyWith(periodDefinitions: entries)
                                      .withoutEntry(def)
                                      .orderedEntries;
                                });
                              },
                              icon: Icon(
                                LucideIcons.trash2,
                                size: 14,
                                color: tokens.urgentStatus.text,
                              ),
                            ),
                        ],
                      ),
                    );
                  }),
                  if (validationError != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tokens.urgentStatus.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: tokens.urgentStatus.text.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        validationError,
                        style: app.fontStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: tokens.urgentStatus.text,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: validationError != null
                  ? null
                  : () {
                      final nextBatches = batchesCtrl.text
                          .split(',')
                          .map((e) => e.trim().toUpperCase())
                          .where((e) => e.isNotEmpty)
                          .toList();
                      Navigator.of(ctx).pop(
                        meta.copyWith(
                          semesterLabel: semCtrl.text.trim(),
                          departmentName: deptCtrl.text.trim(),
                          classTeacher: teacherCtrl.text.trim(),
                          defaultRoomNo: roomCtrl.text.trim(),
                          batches: nextBatches.isEmpty
                              ? (room?.defaultBatchesFromSection ??
                                  const ['B1', 'B2'])
                              : nextBatches,
                          workingDays: workingDays,
                          periodDefinitions:
                              RoomTimetableMeta.rebuildSortedEntries(entries),
                          sourceImageUrl: imgCtrl.text.trim().isEmpty
                              ? null
                              : imgCtrl.text.trim(),
                        ),
                      );
                    },
              child: const Text('Save Schedule'),
            ),
          ],
        );
        },
      ),
    );

    semCtrl.dispose();
    deptCtrl.dispose();
    teacherCtrl.dispose();
    roomCtrl.dispose();
    batchesCtrl.dispose();
    imgCtrl.dispose();

    if (saved == null || !mounted) return;
    setState(() => _busy = true);
    final err = await app.saveTimetableMeta(saved);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      widget.onFeedback(isError: true, text: err);
    } else {
      widget.onFeedback(
        isError: false,
        text: 'Room timetable structure & bell timings saved.',
      );
    }
  }

  Future<void> _openSlotEditor(
    AppController app,
    RoomTimetableMeta initialMeta,
    String roomId,
    ClassRoom? room, {
    TimetableSlot? existing,
  }) async {
    final tokens = app.tokens;
    var workingMeta = initialMeta;
    final activeDays = workingMeta.normalizedWorkingDays;
    var day = existing?.dayOfWeek ??
        (activeDays.contains(_day) ? _day : activeDays.first);
    final dayOptions = {...activeDays, day}.toList()..sort();
    var startPeriod = existing?.startPeriod ??
        (workingMeta.teachingPeriods.firstOrNull?.periodNumber ?? 1);
    var span = (existing?.periodSpan ?? 1).clamp(1, 8);
    final spanOptions = {1, 2, 3, 4, span}.toList()..sort();
    var batch = existing?.batch ?? 'ALL';
    var kind = existing?.slotKind ?? TimetableSlotKind.lecture;
    var isCancelled = existing?.isCancelled ?? false;
    var timingEdited = false;

    final startDef = workingMeta.periodByNumber(startPeriod);
    var periodStartTime = startDef?.startTime ?? '09:00';
    var periodEndTime = startDef?.endTime ?? '09:55';

    final codeCtrl = TextEditingController(text: existing?.courseCode ?? '');
    final nameCtrl = TextEditingController(text: existing?.courseName ?? '');
    final facCtrl = TextEditingController(text: existing?.facultyName ?? '');
    final roomCtrl = TextEditingController(text: existing?.roomOverride ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    final batchOptions = ['ALL', ...workingMeta.batches];
    if (!batchOptions.contains(batch)) batchOptions.add(batch);

    final result = await showDialog<
        ({TimetableSlot slot, RoomTimetableMeta meta, bool saveMeta})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final periods = workingMeta.teachingPeriods;
          if (!periods.any((p) => p.periodNumber == startPeriod) &&
              periods.isNotEmpty) {
            startPeriod = periods.first.periodNumber;
          }
          final slotTimingError = RoomTimetableMeta.validatePeriodTiming(
                periodStartTime,
                periodEndTime,
                label: 'Period $startPeriod',
              ) ??
              RoomTimetableMeta.validateEntries(
                workingMeta
                    .withUpdatedPeriodTiming(
                      startPeriod,
                      startTime: periodStartTime,
                      endTime: periodEndTime,
                    )
                    .periodDefinitions,
              );

          return AlertDialog(
            backgroundColor: tokens.surface,
            title: Text(
              existing == null ? 'Add Timetable Slot' : 'Edit Timetable Slot',
              style: app.fontStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: tokens.inkPrimary,
              ),
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: day,
                            decoration: const InputDecoration(labelText: 'Day'),
                            items: dayOptions
                                .map(
                                  (d) => DropdownMenuItem(
                                    value: d,
                                    child: Text(
                                      TimetableScheduleHelper.dayNamesFull[d - 1],
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setModalState(() => day = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: startPeriod,
                            decoration: const InputDecoration(
                              labelText: 'Period',
                            ),
                            items: periods
                                .map(
                                  (p) => DropdownMenuItem(
                                    value: p.periodNumber,
                                    child: Text('P${p.periodNumber}'),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                final def = workingMeta.periodByNumber(v);
                                setModalState(() {
                                  startPeriod = v;
                                  if (def != null) {
                                    periodStartTime = def.startTime;
                                    periodEndTime = def.endTime;
                                  }
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (periods.length < 16)
                          IconButton.filledTonal(
                            tooltip: 'Add New Period',
                            onPressed: () {
                              setModalState(() {
                                workingMeta = workingMeta.withAddedPeriod();
                                final added = workingMeta.teachingPeriods.last;
                                startPeriod = added.periodNumber;
                                periodStartTime = added.startTime;
                                periodEndTime = added.endTime;
                                timingEdited = true;
                              });
                            },
                            icon: const Icon(LucideIcons.plus, size: 16),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Inline Clock Timing inside Add/Edit Class Panel (supports different college hours)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tokens.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: tokens.surfaceBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Period $startPeriod Timing (College Clock)',
                            style: app.fontStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final next = await _pickClockTime(
                                      ctx,
                                      periodStartTime,
                                    );
                                    if (next != null) {
                                      setModalState(() {
                                        periodStartTime = next;
                                        timingEdited = true;
                                        workingMeta = workingMeta
                                            .withUpdatedPeriodTiming(
                                          startPeriod,
                                          startTime: periodStartTime,
                                          endTime: periodEndTime,
                                        );
                                      });
                                    }
                                  },
                                  icon: const Icon(LucideIcons.clock, size: 13),
                                  label: Text(
                                    'Start: ${TimetablePeriodDef.format12Hour(periodStartTime)}',
                                    style: app.fontStyle(fontSize: 11.5),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final next = await _pickClockTime(
                                      ctx,
                                      periodEndTime,
                                    );
                                    if (next != null) {
                                      setModalState(() {
                                        periodEndTime = next;
                                        timingEdited = true;
                                        workingMeta = workingMeta
                                            .withUpdatedPeriodTiming(
                                          startPeriod,
                                          startTime: periodStartTime,
                                          endTime: periodEndTime,
                                        );
                                      });
                                    }
                                  },
                                  icon: const Icon(LucideIcons.clock, size: 13),
                                  label: Text(
                                    'End: ${TimetablePeriodDef.format12Hour(periodEndTime)}',
                                    style: app.fontStyle(fontSize: 11.5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (slotTimingError != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: tokens.urgentStatus.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: tokens.urgentStatus.text.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Text(
                          slotTimingError,
                          style: app.fontStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.urgentStatus.text,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: span,
                            decoration: const InputDecoration(
                              labelText: 'Span',
                            ),
                            items: spanOptions
                                .map(
                                  (s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(
                                      s == 1
                                          ? '1 Period'
                                          : (s == 2
                                              ? '2 Periods (Lab)'
                                              : '$s Periods'),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() {
                                  span = v;
                                  if (span >= 2 &&
                                      kind == TimetableSlotKind.lecture) {
                                    kind = TimetableSlotKind.lab;
                                  }
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: batch,
                            decoration: InputDecoration(
                              labelText: (room?.section.isNotEmpty ?? false)
                                  ? 'Section ${room!.section} Batch'
                                  : 'Batch',
                            ),
                            items: batchOptions
                                .map(
                                  (b) => DropdownMenuItem(
                                    value: b,
                                    child: Text(
                                      b == 'ALL' ? 'All Batches' : 'Batch $b',
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setModalState(() => batch = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      children: TimetableSlotKind.values
                          .where((k) => k != TimetableSlotKind.free)
                          .map(
                            (k) => ChoiceChip(
                              label: Text(k.displayLabel),
                              selected: kind == k,
                              onSelected: (_) => setModalState(() => kind = k),
                            ),
                          )
                          .toList(),
                    ),
                    if (app.classSubjects.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Quick Fill from Room Subjects',
                        style: app.fontStyle(
                          fontSize: 11,
                          color: tokens.inkSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: app.classSubjects.take(8).map((c) {
                          return ActionChip(
                            label: Text(c.code),
                            onPressed: () {
                              setModalState(() {
                                codeCtrl.text = c.code;
                                nameCtrl.text = c.subject;
                                if (c.instructor.isNotEmpty) {
                                  facCtrl.text = c.instructor;
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: codeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Course Code',
                        hintText: 'e.g. CS 101',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Subject / Activity Name',
                        hintText: 'e.g. Subject / Lab Name',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: facCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Faculty Name(s)',
                        hintText: 'e.g. Faculty Name',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: roomCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Lab / Room Override (Optional)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                      ),
                    ),
                    if (existing != null) ...[
                      const SizedBox(height: 6),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Mark Temporarily Cancelled'),
                        value: isCancelled,
                        onChanged: (v) => setModalState(() => isCancelled = v),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: slotTimingError != null
                    ? null
                    : () {
                        if (nameCtrl.text.trim().isEmpty &&
                            codeCtrl.text.trim().isEmpty) {
                          return;
                        }
                        Navigator.of(ctx).pop((
                          slot: TimetableSlot(
                            id: existing?.id ?? '',
                            roomId: roomId,
                            dayOfWeek: day,
                            startPeriod: startPeriod,
                            periodSpan: span,
                            batch: batch,
                            slotKind: kind,
                            courseCode: codeCtrl.text.trim().toUpperCase(),
                            courseName: nameCtrl.text.trim(),
                            facultyName: facCtrl.text.trim(),
                            roomOverride: roomCtrl.text.trim(),
                            notes: notesCtrl.text.trim(),
                            isCancelled: isCancelled,
                          ),
                          meta: workingMeta.withUpdatedPeriodTiming(
                            startPeriod,
                            startTime: periodStartTime,
                            endTime: periodEndTime,
                          ),
                          saveMeta: timingEdited,
                        ));
                      },
                child: const Text('Save Slot'),
              ),
            ],
          );
        },
      ),
    );

    codeCtrl.dispose();
    nameCtrl.dispose();
    facCtrl.dispose();
    roomCtrl.dispose();
    notesCtrl.dispose();

    if (result == null || !mounted) return;
    setState(() => _busy = true);
    final err = await app.saveTimetableSlot(
      result.slot,
      ensureMeta: result.meta,
      forceSaveMeta: result.saveMeta,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _day = result.slot.dayOfWeek;
    });
    if (err != null) {
      widget.onFeedback(isError: true, text: err);
    } else {
      widget.onFeedback(
        isError: false,
        text:
            'Saved ${result.slot.displayTitle} (${TimetablePeriodDef.format12Hour(periodStartTime)}–${TimetablePeriodDef.format12Hour(periodEndTime)}).',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final roomId = _resolveRoomId(app);

    if (roomId == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: tokens.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: tokens.surfaceBorder),
        ),
        child: Text(
          'Create or join a Class Room first to manage its timetable.',
          style: app.fontStyle(color: tokens.inkSecondary),
        ),
      );
    }

    _ensureRoomLoaded(app, roomId);
    final room = app.rooms.cast<ClassRoom?>().firstWhere(
          (r) => r?.id == roomId,
          orElse: () => null,
        );
    final meta = app.effectiveTimetableMetaForRoom(roomId);
    final slots = app.timetableSlotsForRoom(roomId);
    final workingDays = meta.normalizedWorkingDays;
    if (!workingDays.contains(_day)) {
      _day = workingDays.first;
    }

    final daySlots = TimetableScheduleHelper.slotsForDay(
      slots,
      dayOfWeek: _day,
      selectedBatch: 'ALL',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.isAdmin && app.rooms.length > 1) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: tokens.surfaceBorder),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: roomId,
                items: app.rooms
                    .map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(
                          '${r.roomName}${r.section.isNotEmpty ? ' (Sec ${r.section})' : ''} • ${r.secretCode}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) _switchRoom(app, v);
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Action Studio Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: tokens.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tokens.surfaceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Timetable Studio${room != null ? ' • ${room.roomName}' : ''}',
                style: app.fontStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: tokens.inkPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                [
                  if (room != null && room.institutionLine.isNotEmpty)
                    room.institutionLine,
                  '${meta.teachingPeriods.length} periods/day',
                  'Batches: ${meta.batches.join(", ")}',
                  '${slots.length} slots',
                ].join(' • '),
                style: app.fontStyle(fontSize: 11.5, color: tokens.inkSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _openSlotEditor(app, meta, roomId, room),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Add Class / Lab'),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        _busy ? null : () => _openMetaEditor(app, meta, room),
                    icon: const Icon(LucideIcons.clock, size: 15),
                    label: const Text('Periods & Bell Timings'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy || slots.isEmpty
                        ? null
                        : () async {
                            setState(() => _busy = true);
                            final err =
                                await app.syncSubjectsFromTimetable(roomId);
                            if (!mounted) return;
                            setState(() => _busy = false);
                            widget.onFeedback(
                              isError: err != null,
                              text: err ??
                                  'Synced timetable courses to Room Subjects.',
                            );
                          },
                    icon: const Icon(LucideIcons.refreshCw, size: 14),
                    label: const Text('Sync Subjects'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Dynamic Working Days Selector
        Row(
          children: workingDays.map((d) {
            final active = _day == d;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: d == workingDays.last ? 0 : 6),
                child: ChoiceChip(
                  label: Text(TimetableScheduleHelper.dayNamesShort[d - 1]),
                  selected: active,
                  onSelected: (_) => setState(() => _day = d),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),

        if (daySlots.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: tokens.surfaceBorder),
            ),
            child: Column(
              children: [
                Text(
                  'No classes added for ${TimetableScheduleHelper.dayNamesFull[_day - 1]}.',
                  style: app.fontStyle(color: tokens.inkSecondary),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => _openSlotEditor(app, meta, roomId, room),
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: Text(
                    'Add ${TimetableScheduleHelper.dayNamesShort[_day - 1]} Class',
                  ),
                ),
              ],
            ),
          )
        else
          ...daySlots.map((slot) {
            final timing = TimetableScheduleHelper.slotTiming(meta, slot);
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: tokens.surfaceBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'P${slot.startPeriod}${slot.periodSpan > 1 ? '–${slot.endPeriod}' : ''} • ${timing.formattedRange}${slot.batch != 'ALL' ? ' • Batch ${slot.batch}' : ''}',
                          style: app.fontStyle(
                            mono: true,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.accentText,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${slot.courseCode.isNotEmpty ? '${slot.courseCode} — ' : ''}${slot.displayTitle}',
                          style: app.fontStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                        if (slot.facultyName.isNotEmpty)
                          Text(
                            slot.facultyName,
                            style: app.fontStyle(
                              fontSize: 11.5,
                              color: tokens.inkSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit Slot',
                    onPressed: () => _openSlotEditor(
                      app,
                      meta,
                      roomId,
                      room,
                      existing: slot,
                    ),
                    icon: Icon(
                      LucideIcons.pencil,
                      size: 16,
                      color: tokens.inkPrimary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete Slot',
                    onPressed: () async {
                      final err = await app.deleteTimetableSlot(
                        slot.id,
                        roomId: roomId,
                      );
                      if (!mounted) return;
                      widget.onFeedback(
                        isError: err != null,
                        text: err ?? 'Removed ${slot.displayTitle}.',
                      );
                    },
                    icon: Icon(
                      LucideIcons.trash2,
                      size: 16,
                      color: tokens.urgentStatus.text,
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
