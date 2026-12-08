import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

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

  Future<void> _switchRoom(AppController app, String nextRoomId) async {
    setState(() => _roomId = nextRoomId);
    await app.refreshTimetable(roomId: nextRoomId);
  }

  Future<void> _loadPreset(AppController app, String roomId) async {
    if (app.timetableSlots.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace Current Timetable?'),
          content: const Text(
            'This loads the sample 1BTPHY E (Even Sem) Mon–Sat schedule including E1/E2 split labs and replaces existing slots in this room.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Load Preset'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    final err = await app.loadChristPresetIntoRoom(roomId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      widget.onFeedback(isError: true, text: err);
    } else {
      widget.onFeedback(
        isError: false,
        text: 'Loaded 1BTPHY E weekly timetable preset.',
      );
    }
  }

  Future<void> _openMetaEditor(
    AppController app,
    RoomTimetableMeta meta,
  ) async {
    final tokens = app.tokens;
    final semCtrl = TextEditingController(text: meta.semesterLabel);
    final deptCtrl = TextEditingController(text: meta.departmentName);
    final teacherCtrl = TextEditingController(text: meta.classTeacher);
    final roomCtrl = TextEditingController(text: meta.defaultRoomNo);
    final batchesCtrl = TextEditingController(text: meta.batches.join(', '));
    final imgCtrl = TextEditingController(text: meta.sourceImageUrl ?? '');

    final periodCtrls = meta.orderedEntries
        .map(
          (p) => (
            def: p,
            start: TextEditingController(text: p.startTime),
            end: TextEditingController(text: p.endTime),
          ),
        )
        .toList();

    final saved = await showDialog<RoomTimetableMeta>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: tokens.surface,
        title: Text(
          'Timetable Header & Bell Timings',
          style: app.fontStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: tokens.inkPrimary,
          ),
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: semCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Academic Term / Semester',
                    hintText: '2026-27 (EVEN SEM)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: deptCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Department',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: teacherCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Class Teacher',
                    hintText: 'Dr. Tanujit Biswas',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: roomCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Default Room No',
                    hintText: 'Block II • Room 304',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: batchesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Lab Batches (comma separated)',
                    hintText: 'E1, E2',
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
                Text(
                  'Period Timings (24h HH:mm)',
                  style: app.fontStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.inkPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                ...periodCtrls.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 92,
                          child: Text(
                            entry.def.label,
                            style: app.fontStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: entry.start,
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'Start',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: entry.end,
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: 'End',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
            onPressed: () {
              final nextBatches = batchesCtrl.text
                  .split(',')
                  .map((e) => e.trim().toUpperCase())
                  .where((e) => e.isNotEmpty)
                  .toList();
              final nextDefs = periodCtrls
                  .map(
                    (e) => e.def.copyWith(
                      startTime: e.start.text.trim(),
                      endTime: e.end.text.trim(),
                    ),
                  )
                  .toList();
              Navigator.of(ctx).pop(
                meta.copyWith(
                  semesterLabel: semCtrl.text.trim(),
                  departmentName: deptCtrl.text.trim(),
                  classTeacher: teacherCtrl.text.trim(),
                  defaultRoomNo: roomCtrl.text.trim(),
                  batches: nextBatches.isEmpty ? const ['E1', 'E2'] : nextBatches,
                  periodDefinitions: nextDefs,
                  sourceImageUrl: imgCtrl.text.trim().isEmpty
                      ? null
                      : imgCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Save Header'),
          ),
        ],
      ),
    );

    semCtrl.dispose();
    deptCtrl.dispose();
    teacherCtrl.dispose();
    roomCtrl.dispose();
    batchesCtrl.dispose();
    imgCtrl.dispose();
    for (final p in periodCtrls) {
      p.start.dispose();
      p.end.dispose();
    }

    if (saved == null || !mounted) return;
    setState(() => _busy = true);
    final err = await app.saveTimetableMeta(saved);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      widget.onFeedback(isError: true, text: err);
    } else {
      widget.onFeedback(isError: false, text: 'Timetable header & bell timings saved.');
    }
  }

  Future<void> _openSlotEditor(
    AppController app,
    RoomTimetableMeta meta,
    String roomId, {
    TimetableSlot? existing,
  }) async {
    final tokens = app.tokens;
    var day = existing?.dayOfWeek ?? _day;
    var startPeriod = existing?.startPeriod ?? 1;
    var span = existing?.periodSpan ?? 1;
    var batch = existing?.batch ?? 'ALL';
    var kind = existing?.slotKind ?? TimetableSlotKind.lecture;
    var isCancelled = existing?.isCancelled ?? false;

    final codeCtrl = TextEditingController(text: existing?.courseCode ?? '');
    final nameCtrl = TextEditingController(text: existing?.courseName ?? '');
    final facCtrl = TextEditingController(text: existing?.facultyName ?? '');
    final roomCtrl = TextEditingController(text: existing?.roomOverride ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    final batchOptions = ['ALL', ...meta.batches];
    if (!batchOptions.contains(batch)) batchOptions.add(batch);

    final result = await showDialog<TimetableSlot>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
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
            width: 420,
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
                          items: List.generate(
                            6,
                            (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text(TimetableScheduleHelper.dayNamesFull[i]),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) setModalState(() => day = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: startPeriod,
                          decoration: const InputDecoration(labelText: 'Period'),
                          items: meta.teachingPeriods
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.periodNumber,
                                  child: Text(p.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => startPeriod = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: span,
                          decoration: const InputDecoration(labelText: 'Span'),
                          items: const [
                            DropdownMenuItem(value: 1, child: Text('1 Period')),
                            DropdownMenuItem(
                              value: 2,
                              child: Text('2 Periods (Lab)'),
                            ),
                            DropdownMenuItem(value: 3, child: Text('3 Periods')),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              setModalState(() {
                                span = v;
                                if (span >= 2 && kind == TimetableSlotKind.lecture) {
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
                          decoration: const InputDecoration(labelText: 'Batch'),
                          items: batchOptions
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b,
                                  child: Text(b == 'ALL' ? 'All Batches' : b),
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
                      'Quick Fill from Subjects',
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
                      hintText: 'PH 232P',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Course / Activity Name',
                      hintText: 'PHYSICS / Placement Training',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: facCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Faculty Name(s)',
                      hintText: 'Dr. Tanujit Biswas',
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
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty && codeCtrl.text.trim().isEmpty) {
                  return;
                }
                Navigator.of(ctx).pop(
                  TimetableSlot(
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
                );
              },
              child: const Text('Save Slot'),
            ),
          ],
        ),
      ),
    );

    codeCtrl.dispose();
    nameCtrl.dispose();
    facCtrl.dispose();
    roomCtrl.dispose();
    notesCtrl.dispose();

    if (result == null || !mounted) return;
    setState(() => _busy = true);
    final err = await app.saveTimetableSlot(result, ensureMeta: meta);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _day = result.dayOfWeek;
    });
    if (err != null) {
      widget.onFeedback(isError: true, text: err);
    } else {
      widget.onFeedback(
        isError: false,
        text: 'Saved ${result.displayTitle} to ${TimetableScheduleHelper.dayNamesShort[result.dayOfWeek - 1]}.',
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

    final meta = app.timetableMeta?.roomId == roomId
        ? app.timetableMeta!
        : RoomTimetableMeta(roomId: roomId);
    final slots = app.timetableSlots
        .where((s) => s.roomId == roomId)
        .toList();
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
                        child: Text('${r.roomName} (${r.secretCode})'),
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
                'Timetable Studio',
                style: app.fontStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: tokens.inkPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${meta.semesterLabel} • Batches: ${meta.batches.join(", ")} • ${slots.length} slots',
                style: app.fontStyle(fontSize: 12, color: tokens.inkSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _openSlotEditor(app, meta, roomId),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Add Class / Lab'),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        _busy ? null : () => _openMetaEditor(app, meta),
                    icon: const Icon(LucideIcons.clock, size: 15),
                    label: const Text('Header & Timings'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _loadPreset(app, roomId),
                    icon: const Icon(LucideIcons.sparkles, size: 15),
                    label: const Text('1BTPHY E Preset'),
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
                              text: err ?? 'Synced timetable courses to Room Subjects.',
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

        // Mon-Sat Selector
        Row(
          children: List.generate(6, (idx) {
            final d = idx + 1;
            final active = _day == d;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: idx == 5 ? 0 : 6),
                child: ChoiceChip(
                  label: Text(TimetableScheduleHelper.dayNamesShort[idx]),
                  selected: active,
                  onSelected: (_) => setState(() => _day = d),
                ),
              ),
            );
          }),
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
                  onPressed: () => _openSlotEditor(app, meta, roomId),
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
                    onPressed: () =>
                        _openSlotEditor(app, meta, roomId, existing: slot),
                    icon: Icon(
                      LucideIcons.pencil,
                      size: 16,
                      color: tokens.inkPrimary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete Slot',
                    onPressed: () async {
                      final err = await app.deleteTimetableSlot(slot.id);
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
