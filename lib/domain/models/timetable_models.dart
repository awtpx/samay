import 'academic_models.dart';
import 'attendance_models.dart';

enum TimetableSlotKind {
  lecture('lecture', 'Lecture'),
  lab('lab', 'Lab'),
  activity('activity', 'Activity'),
  free('free', 'Free');

  const TimetableSlotKind(this.wireValue, this.displayLabel);
  final String wireValue;
  final String displayLabel;

  static TimetableSlotKind fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final v in values) {
      if (v.wireValue == normalized) return v;
    }
    return TimetableSlotKind.lecture;
  }
}

class TimetablePeriodDef {
  const TimetablePeriodDef({
    required this.periodNumber,
    required this.label,
    required this.startTime,
    required this.endTime,
    this.isBreak = false,
    required this.sortOrder,
  });

  /// 1..10 for active teaching periods, 0 for Lunch / break rows.
  final int periodNumber;
  final String label;
  final String startTime; // HH:mm 24-hour
  final String endTime; // HH:mm 24-hour
  final bool isBreak;
  final int sortOrder;

  int get startMinutes => _parseHhMm(startTime) ?? 540;
  int get endMinutes => _parseHhMm(endTime) ?? (startMinutes + 55);

  static int? _parseHhMm(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  static String format12Hour(String hhmm) {
    final total = _parseHhMm(hhmm);
    if (total == null) return hhmm;
    final h24 = total ~/ 60;
    final m = total % 60;
    final suffix = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $suffix';
  }

  String get formattedRange =>
      '${format12Hour(startTime)} – ${format12Hour(endTime)}';

  static String minutesToHhMm(int totalMinutes) {
    final wrapped = ((totalMinutes % 1440) + 1440) % 1440;
    final h = (wrapped ~/ 60).toString().padLeft(2, '0');
    final m = (wrapped % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  factory TimetablePeriodDef.fromJson(Map<String, dynamic> json) =>
      TimetablePeriodDef(
        periodNumber: (json['periodNumber'] as num?)?.toInt() ??
            (json['period_number'] as num?)?.toInt() ??
            1,
        label: json['label']?.toString() ?? 'Period',
        startTime:
            json['startTime']?.toString() ?? json['start_time']?.toString() ?? '09:00',
        endTime:
            json['endTime']?.toString() ?? json['end_time']?.toString() ?? '09:55',
        isBreak: json['isBreak'] == true || json['is_break'] == true,
        sortOrder: (json['sortOrder'] as num?)?.toInt() ??
            (json['sort_order'] as num?)?.toInt() ??
            1,
      );

  Map<String, dynamic> toJson() => {
        'periodNumber': periodNumber,
        'label': label,
        'startTime': startTime,
        'endTime': endTime,
        'isBreak': isBreak,
        'sortOrder': sortOrder,
      };

  TimetablePeriodDef copyWith({
    int? periodNumber,
    String? label,
    String? startTime,
    String? endTime,
    bool? isBreak,
    int? sortOrder,
  }) =>
      TimetablePeriodDef(
        periodNumber: periodNumber ?? this.periodNumber,
        label: label ?? this.label,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        isBreak: isBreak ?? this.isBreak,
        sortOrder: sortOrder ?? this.sortOrder,
      );

  static const List<TimetablePeriodDef> standardDefaults = [
    TimetablePeriodDef(
      periodNumber: 1,
      label: 'Period 1',
      startTime: '09:00',
      endTime: '09:55',
      sortOrder: 1,
    ),
    TimetablePeriodDef(
      periodNumber: 2,
      label: 'Period 2',
      startTime: '09:55',
      endTime: '10:50',
      sortOrder: 2,
    ),
    TimetablePeriodDef(
      periodNumber: 3,
      label: 'Period 3',
      startTime: '11:05',
      endTime: '12:00',
      sortOrder: 3,
    ),
    TimetablePeriodDef(
      periodNumber: 4,
      label: 'Period 4',
      startTime: '12:00',
      endTime: '12:55',
      sortOrder: 4,
    ),
    TimetablePeriodDef(
      periodNumber: 0,
      label: 'Lunch Break',
      startTime: '12:55',
      endTime: '13:45',
      isBreak: true,
      sortOrder: 5,
    ),
    TimetablePeriodDef(
      periodNumber: 5,
      label: 'Period 5',
      startTime: '13:45',
      endTime: '14:40',
      sortOrder: 6,
    ),
    TimetablePeriodDef(
      periodNumber: 6,
      label: 'Period 6',
      startTime: '14:40',
      endTime: '15:35',
      sortOrder: 7,
    ),
  ];
}

class RoomTimetableMeta {
  const RoomTimetableMeta({
    required this.roomId,
    this.semesterLabel = '',
    this.departmentName = '',
    this.classTeacher = '',
    this.defaultRoomNo = '',
    this.batches = const ['B1', 'B2'],
    this.workingDays = const [1, 2, 3, 4, 5, 6],
    this.periodDefinitions = TimetablePeriodDef.standardDefaults,
    this.sourceImageUrl,
    this.updatedAt,
  });

  final String roomId;
  final String semesterLabel;
  final String departmentName;
  final String classTeacher;
  final String defaultRoomNo;
  final List<String> batches;
  final List<int> workingDays;
  final List<TimetablePeriodDef> periodDefinitions;
  final String? sourceImageUrl;
  final String? updatedAt;

  factory RoomTimetableMeta.forRoom(ClassRoom room) => RoomTimetableMeta(
        roomId: room.id,
        semesterLabel: room.semesterBadge,
        departmentName: room.institutionLine.isNotEmpty
            ? room.institutionLine
            : room.roomName,
        classTeacher: room.classTeacher.trim(),
        batches: room.defaultBatchesFromSection,
      );

  /// Validates a single start/end clock range and catches AM/PM mixups
  /// (for example 11:00 AM - 11:55 PM instead of 11:00 AM - 11:55 AM).
  static String? validatePeriodTiming(
    String startTime,
    String endTime, {
    String label = 'Period',
  }) {
    final startMin = TimetablePeriodDef._parseHhMm(startTime);
    final endMin = TimetablePeriodDef._parseHhMm(endTime);
    if (startMin == null || endMin == null) {
      return 'Invalid clock time format for $label.';
    }
    if (endMin <= startMin) {
      return '$label end time (${TimetablePeriodDef.format12Hour(endTime)}) must be after start time (${TimetablePeriodDef.format12Hour(startTime)}).';
    }
    final duration = endMin - startMin;
    if (duration > 240) {
      return '$label spans ${(duration / 60).toStringAsFixed(1)} hrs (${TimetablePeriodDef.format12Hour(startTime)} – ${TimetablePeriodDef.format12Hour(endTime)}). Check AM/PM on the end time.';
    }
    return null;
  }

  /// Validates all period/break rows for valid ranges and non-overlapping times.
  static String? validateEntries(List<TimetablePeriodDef> entries) {
    for (final entry in entries) {
      final name = entry.isBreak ? entry.label : 'Period ${entry.periodNumber}';
      final err = validatePeriodTiming(
        entry.startTime,
        entry.endTime,
        label: name,
      );
      if (err != null) return err;
    }
    final sorted = rebuildSortedEntries(entries);
    for (var i = 1; i < sorted.length; i++) {
      final prev = sorted[i - 1];
      final curr = sorted[i];
      if (curr.startMinutes < prev.endMinutes) {
        final prevName = prev.isBreak ? prev.label : 'Period ${prev.periodNumber}';
        final currName = curr.isBreak ? curr.label : 'Period ${curr.periodNumber}';
        return '$currName (${TimetablePeriodDef.format12Hour(curr.startTime)}) overlaps with $prevName ending at ${TimetablePeriodDef.format12Hour(prev.endTime)}.';
      }
    }
    return null;
  }

  List<int> get normalizedWorkingDays {
    final clean = workingDays.where((d) => d >= 1 && d <= 6).toSet().toList()
      ..sort();
    return clean.isEmpty ? const [1, 2, 3, 4, 5, 6] : clean;
  }

  List<TimetablePeriodDef> get orderedEntries =>
      [...periodDefinitions]..sort((a, b) {
        final cmp = a.sortOrder.compareTo(b.sortOrder);
        if (cmp != 0) return cmp;
        return a.startMinutes.compareTo(b.startMinutes);
      });

  List<TimetablePeriodDef> get teachingPeriods =>
      orderedEntries.where((p) => !p.isBreak && p.periodNumber > 0).toList();

  int get nextPeriodNumber {
    var maxP = 0;
    for (final p in teachingPeriods) {
      if (p.periodNumber > maxP) maxP = p.periodNumber;
    }
    return (maxP + 1).clamp(1, 16);
  }

  static List<TimetablePeriodDef> rebuildSortedEntries(
    List<TimetablePeriodDef> raw,
  ) {
    final sorted = [...raw]
      ..sort((a, b) {
        final cmp = a.startMinutes.compareTo(b.startMinutes);
        if (cmp != 0) return cmp;
        if (a.isBreak != b.isBreak) return a.isBreak ? -1 : 1;
        return a.periodNumber.compareTo(b.periodNumber);
      });
    return [
      for (var i = 0; i < sorted.length; i++)
        sorted[i].copyWith(sortOrder: i + 1),
    ];
  }

  RoomTimetableMeta withUpdatedPeriodTiming(
    int periodNumber, {
    required String startTime,
    required String endTime,
    String? label,
  }) {
    final exists = teachingPeriods.any((p) => p.periodNumber == periodNumber);
    final updated = exists
        ? periodDefinitions
            .map(
              (p) => (!p.isBreak && p.periodNumber == periodNumber)
                  ? p.copyWith(
                      startTime: startTime,
                      endTime: endTime,
                      label: label ?? p.label,
                    )
                  : p,
            )
            .toList()
        : [
            ...periodDefinitions,
            TimetablePeriodDef(
              periodNumber: periodNumber,
              label: label ?? 'Period $periodNumber',
              startTime: startTime,
              endTime: endTime,
              sortOrder: periodDefinitions.length + 1,
            ),
          ];
    return copyWith(periodDefinitions: rebuildSortedEntries(updated));
  }

  RoomTimetableMeta withAddedPeriod({
    String? startTime,
    String? endTime,
    String? label,
  }) {
    final nextNum = nextPeriodNumber;
    final lastTeaching =
        teachingPeriods.isNotEmpty ? teachingPeriods.last : null;
    final startMin = lastTeaching?.endMinutes ?? 540;
    final computedStart = startTime ?? TimetablePeriodDef.minutesToHhMm(startMin);
    final computedEnd =
        endTime ?? TimetablePeriodDef.minutesToHhMm(startMin + 55);
    final nextList = [
      ...periodDefinitions,
      TimetablePeriodDef(
        periodNumber: nextNum,
        label: (label != null && label.trim().isNotEmpty)
            ? label.trim()
            : 'Period $nextNum',
        startTime: computedStart,
        endTime: computedEnd,
        sortOrder: periodDefinitions.length + 1,
      ),
    ];
    return copyWith(periodDefinitions: rebuildSortedEntries(nextList));
  }

  RoomTimetableMeta withAddedBreak({
    required String label,
    required String startTime,
    required String endTime,
  }) {
    final nextList = [
      ...periodDefinitions,
      TimetablePeriodDef(
        periodNumber: 0,
        label: label.trim().isEmpty ? 'Break' : label.trim(),
        startTime: startTime,
        endTime: endTime,
        isBreak: true,
        sortOrder: periodDefinitions.length + 1,
      ),
    ];
    return copyWith(periodDefinitions: rebuildSortedEntries(nextList));
  }

  RoomTimetableMeta withoutEntry(TimetablePeriodDef target) {
    final remaining = periodDefinitions.where((p) {
      if (target.isBreak) {
        return !(p.isBreak &&
            p.sortOrder == target.sortOrder &&
            p.label == target.label);
      }
      return p.isBreak || p.periodNumber != target.periodNumber;
    }).toList();
    if (remaining.where((p) => !p.isBreak).isEmpty) return this;
    // Re-number teaching periods cleanly? Keep explicit periodNumbers intact so slots don't shift unexpectedly.
    return copyWith(periodDefinitions: rebuildSortedEntries(remaining));
  }

  TimetablePeriodDef? periodByNumber(int num) {
    for (final p in periodDefinitions) {
      if (!p.isBreak && p.periodNumber == num) return p;
    }
    return null;
  }

  factory RoomTimetableMeta.fromJson(Map<String, dynamic> json) {
    final batchesRaw = json['batches'];
    final batches = <String>[];
    if (batchesRaw is List) {
      for (final b in batchesRaw) {
        final clean = b.toString().trim();
        if (clean.isNotEmpty) batches.add(clean);
      }
    }

    final daysRaw = json['working_days'] ?? json['workingDays'];
    final days = <int>[];
    if (daysRaw is List) {
      for (final d in daysRaw) {
        final numVal = (d as num?)?.toInt() ?? int.tryParse(d.toString());
        if (numVal != null && numVal >= 1 && numVal <= 6) {
          days.add(numVal);
        }
      }
    }

    final defsRaw = json['period_definitions'] ?? json['periodDefinitions'];
    final defs = <TimetablePeriodDef>[];
    if (defsRaw is List) {
      for (final item in defsRaw) {
        if (item is Map) {
          defs.add(
            TimetablePeriodDef.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    return RoomTimetableMeta(
      roomId: json['room_id']?.toString() ?? json['roomId']?.toString() ?? '',
      semesterLabel: json['semester_label']?.toString() ??
          json['semesterLabel']?.toString() ??
          '',
      departmentName: json['department_name']?.toString() ??
          json['departmentName']?.toString() ??
          '',
      classTeacher: json['class_teacher']?.toString() ??
          json['classTeacher']?.toString() ??
          '',
      defaultRoomNo: json['default_room_no']?.toString() ??
          json['defaultRoomNo']?.toString() ??
          '',
      batches: batches.isEmpty ? const ['B1', 'B2'] : batches,
      workingDays: days.isEmpty ? const [1, 2, 3, 4, 5, 6] : (days..sort()),
      periodDefinitions:
          defs.isEmpty ? TimetablePeriodDef.standardDefaults : defs,
      sourceImageUrl: json['source_image_url']?.toString() ??
          json['sourceImageUrl']?.toString(),
      updatedAt:
          json['updated_at']?.toString() ?? json['updatedAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'room_id': roomId,
        'semester_label': semesterLabel,
        'department_name': departmentName,
        'class_teacher': classTeacher,
        'default_room_no': defaultRoomNo,
        'batches': batches,
        'working_days': normalizedWorkingDays,
        'period_definitions': periodDefinitions.map((p) => p.toJson()).toList(),
        if (sourceImageUrl != null && sourceImageUrl!.isNotEmpty)
          'source_image_url': sourceImageUrl,
        if (updatedAt != null) 'updated_at': updatedAt,
      };

  RoomTimetableMeta copyWith({
    String? roomId,
    String? semesterLabel,
    String? departmentName,
    String? classTeacher,
    String? defaultRoomNo,
    List<String>? batches,
    List<int>? workingDays,
    List<TimetablePeriodDef>? periodDefinitions,
    String? sourceImageUrl,
    String? updatedAt,
  }) =>
      RoomTimetableMeta(
        roomId: roomId ?? this.roomId,
        semesterLabel: semesterLabel ?? this.semesterLabel,
        departmentName: departmentName ?? this.departmentName,
        classTeacher: classTeacher ?? this.classTeacher,
        defaultRoomNo: defaultRoomNo ?? this.defaultRoomNo,
        batches: batches ?? this.batches,
        workingDays: workingDays ?? this.workingDays,
        periodDefinitions: periodDefinitions ?? this.periodDefinitions,
        sourceImageUrl: sourceImageUrl ?? this.sourceImageUrl,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

class TimetableSlot {
  const TimetableSlot({
    required this.id,
    required this.roomId,
    required this.dayOfWeek,
    required this.startPeriod,
    this.periodSpan = 1,
    this.batch = 'ALL',
    this.slotKind = TimetableSlotKind.lecture,
    required this.courseCode,
    required this.courseName,
    this.facultyName = '',
    this.roomOverride = '',
    this.notes = '',
    this.isCancelled = false,
    this.updatedAt,
  });

  final String id;
  final String roomId;
  final int dayOfWeek; // 1 = MON .. 6 = SAT
  final int startPeriod;
  final int periodSpan;
  final String batch; // 'ALL', 'E1', 'E2'
  final TimetableSlotKind slotKind;
  final String courseCode;
  final String courseName;
  final String facultyName;
  final String roomOverride;
  final String notes;
  final bool isCancelled;
  final String? updatedAt;

  int get endPeriod => startPeriod + periodSpan - 1;

  bool coversPeriod(int period) =>
      period >= startPeriod && period <= endPeriod;

  bool matchesBatch(String selectedBatch) {
    final normSelected = selectedBatch.trim().toUpperCase();
    final normSlot = batch.trim().toUpperCase();
    if (normSelected.isEmpty || normSelected == 'ALL') return true;
    return normSlot == 'ALL' || normSlot == normSelected;
  }

  String effectiveRoom(RoomTimetableMeta meta) =>
      roomOverride.trim().isNotEmpty ? roomOverride.trim() : meta.defaultRoomNo;

  String get displayTitle => courseName.trim().isNotEmpty
      ? courseName.trim()
      : (courseCode.trim().isNotEmpty ? courseCode.trim() : slotKind.displayLabel);

  factory TimetableSlot.fromJson(Map<String, dynamic> json) => TimetableSlot(
        id: json['id']?.toString() ?? '',
        roomId: json['room_id']?.toString() ?? json['roomId']?.toString() ?? '',
        dayOfWeek: (json['day_of_week'] as num?)?.toInt() ??
            (json['dayOfWeek'] as num?)?.toInt() ??
            1,
        startPeriod: (json['start_period'] as num?)?.toInt() ??
            (json['startPeriod'] as num?)?.toInt() ??
            1,
        periodSpan: ((json['period_span'] as num?)?.toInt() ??
                (json['periodSpan'] as num?)?.toInt() ??
                1)
            .clamp(1, 8),
        batch: (json['batch']?.toString().trim().isNotEmpty ?? false)
            ? json['batch'].toString().trim()
            : 'ALL',
        slotKind: TimetableSlotKind.fromWire(
          json['slot_kind']?.toString() ?? json['slotKind']?.toString(),
        ),
        courseCode: json['course_code']?.toString() ??
            json['courseCode']?.toString() ??
            '',
        courseName: json['course_name']?.toString() ??
            json['courseName']?.toString() ??
            '',
        facultyName: json['faculty_name']?.toString() ??
            json['facultyName']?.toString() ??
            '',
        roomOverride: json['room_override']?.toString() ??
            json['roomOverride']?.toString() ??
            '',
        notes: json['notes']?.toString() ?? '',
        isCancelled: json['is_cancelled'] == true || json['isCancelled'] == true,
        updatedAt:
            json['updated_at']?.toString() ?? json['updatedAt']?.toString(),
      );

  Map<String, dynamic> toJson({bool includeId = true}) => {
        if (includeId && id.isNotEmpty) 'id': id,
        'room_id': roomId,
        'day_of_week': dayOfWeek,
        'start_period': startPeriod,
        'period_span': periodSpan,
        'batch': batch,
        'slot_kind': slotKind.wireValue,
        'course_code': courseCode,
        'course_name': courseName,
        'faculty_name': facultyName,
        'room_override': roomOverride,
        'notes': notes,
        'is_cancelled': isCancelled,
        if (updatedAt != null) 'updated_at': updatedAt,
      };

  TimetableSlot copyWith({
    String? id,
    String? roomId,
    int? dayOfWeek,
    int? startPeriod,
    int? periodSpan,
    String? batch,
    TimetableSlotKind? slotKind,
    String? courseCode,
    String? courseName,
    String? facultyName,
    String? roomOverride,
    String? notes,
    bool? isCancelled,
    String? updatedAt,
  }) =>
      TimetableSlot(
        id: id ?? this.id,
        roomId: roomId ?? this.roomId,
        dayOfWeek: dayOfWeek ?? this.dayOfWeek,
        startPeriod: startPeriod ?? this.startPeriod,
        periodSpan: periodSpan ?? this.periodSpan,
        batch: batch ?? this.batch,
        slotKind: slotKind ?? this.slotKind,
        courseCode: courseCode ?? this.courseCode,
        courseName: courseName ?? this.courseName,
        facultyName: facultyName ?? this.facultyName,
        roomOverride: roomOverride ?? this.roomOverride,
        notes: notes ?? this.notes,
        isCancelled: isCancelled ?? this.isCancelled,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

class TimetableCourseSummary {
  const TimetableCourseSummary({
    required this.courseCode,
    required this.courseName,
    required this.faculties,
    required this.weeklyLectureHours,
    required this.weeklyLabHours,
    required this.slotKind,
  });

  final String courseCode;
  final String courseName;
  final List<String> faculties;
  final int weeklyLectureHours;
  final int weeklyLabHours;
  final TimetableSlotKind slotKind;

  int get totalHours => weeklyLectureHours + weeklyLabHours;
}

class TimetableLiveStatus {
  const TimetableLiveStatus({
    this.currentSlot,
    this.nextSlot,
    this.nextSlotDayOfWeek,
    this.nextSlotDayLabel = 'Today',
    this.isLunchBreak = false,
    this.minutesRemaining,
    this.minutesUntilNext,
    this.currentProgress = 0,
  });

  final TimetableSlot? currentSlot;
  final TimetableSlot? nextSlot;
  final int? nextSlotDayOfWeek;
  final String nextSlotDayLabel;
  final bool isLunchBreak;
  final int? minutesRemaining;
  final int? minutesUntilNext;
  final double currentProgress;
}

class TimetableScheduleHelper {
  TimetableScheduleHelper._();

  static const List<String> dayNamesShort = [
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
  ];

  static const List<String> dayNamesFull = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  static String normalizeCode(String raw) =>
      raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static SubjectAttendance? findAttendanceMatch(
    String courseCode,
    AttendanceSnapshot? snapshot,
  ) {
    if (snapshot == null || courseCode.trim().isEmpty) return null;
    final norm = normalizeCode(courseCode);
    if (norm.isEmpty) return null;
    for (final s in snapshot.subjects) {
      if (normalizeCode(s.code) == norm) return s;
    }
    // Partial prefix match (e.g. "EG 235" matching "EG235L" or vice-versa)
    for (final s in snapshot.subjects) {
      final sc = normalizeCode(s.code);
      if (sc.isNotEmpty && (sc.contains(norm) || norm.contains(sc))) {
        return s;
      }
    }
    return null;
  }

  static ({int startMinutes, int endMinutes, String formattedRange})
      slotTiming(RoomTimetableMeta meta, TimetableSlot slot) {
    final startDef = meta.periodByNumber(slot.startPeriod);
    final endDef = meta.periodByNumber(slot.endPeriod) ?? startDef;
    if (startDef == null) {
      return (
        startMinutes: 540,
        endMinutes: 595,
        formattedRange: 'Period ${slot.startPeriod}',
      );
    }
    final sMin = startDef.startMinutes;
    final eMin = (endDef ?? startDef).endMinutes;
    return (
      startMinutes: sMin,
      endMinutes: eMin,
      formattedRange:
          '${TimetablePeriodDef.format12Hour(startDef.startTime)} – ${TimetablePeriodDef.format12Hour((endDef ?? startDef).endTime)}',
    );
  }

  static List<TimetableSlot> slotsForDay(
    List<TimetableSlot> allSlots, {
    required int dayOfWeek,
    String selectedBatch = 'ALL',
  }) {
    final list = allSlots
        .where(
          (s) =>
              s.dayOfWeek == dayOfWeek &&
              s.slotKind != TimetableSlotKind.free &&
              s.matchesBatch(selectedBatch),
        )
        .toList();
    list.sort((a, b) {
      final cmp = a.startPeriod.compareTo(b.startPeriod);
      if (cmp != 0) return cmp;
      return a.batch.compareTo(b.batch);
    });
    return list;
  }

  static TimetableLiveStatus resolveLiveStatus({
    required DateTime now,
    required RoomTimetableMeta meta,
    required List<TimetableSlot> slots,
    String selectedBatch = 'ALL',
  }) {
    if (slots.isEmpty) return const TimetableLiveStatus();
    final nowMinutes = now.hour * 60 + now.minute;
    final weekday = now.weekday; // 1=MON .. 7=SUN

    TimetableSlot? currentSlot;
    TimetableSlot? nextToday;
    var isLunch = false;
    int? minsRem;
    int? minsUntil;
    double progress = 0;

    final allowedDays = meta.normalizedWorkingDays;
    if (allowedDays.contains(weekday)) {
      for (final p in meta.orderedEntries) {
        if (p.isBreak &&
            nowMinutes >= p.startMinutes &&
            nowMinutes < p.endMinutes) {
          isLunch = true;
          break;
        }
      }

      final todaySlots = slotsForDay(
        slots,
        dayOfWeek: weekday,
        selectedBatch: selectedBatch,
      ).where((s) => !s.isCancelled).toList();

      var bestStartMinutes = -1;
      var bestDurationMinutes = 999999;
      int? earliestNextStart;

      for (final slot in todaySlots) {
        final timing = slotTiming(meta, slot);
        if (timing.endMinutes <= timing.startMinutes) continue;
        final slotDuration = (timing.endMinutes - timing.startMinutes).clamp(1, 1440);

        if (nowMinutes >= timing.startMinutes &&
            nowMinutes < timing.endMinutes) {
          final isBetterMatch = currentSlot == null ||
              timing.startMinutes > bestStartMinutes ||
              (timing.startMinutes == bestStartMinutes &&
                  slotDuration < bestDurationMinutes);
          if (isBetterMatch) {
            currentSlot = slot;
            bestStartMinutes = timing.startMinutes;
            bestDurationMinutes = slotDuration;
            minsRem = (timing.endMinutes - nowMinutes).clamp(0, slotDuration);
            progress =
                ((nowMinutes - timing.startMinutes) / slotDuration).clamp(0.0, 1.0);
          }
        } else if (timing.startMinutes > nowMinutes) {
          if (earliestNextStart == null || timing.startMinutes < earliestNextStart) {
            nextToday = slot;
            earliestNextStart = timing.startMinutes;
            minsUntil = timing.startMinutes - nowMinutes;
          }
        }
      }
    }

    if (currentSlot != null || nextToday != null) {
      return TimetableLiveStatus(
        currentSlot: currentSlot,
        nextSlot: nextToday,
        nextSlotDayOfWeek: nextToday != null ? weekday : null,
        nextSlotDayLabel: 'Today',
        isLunchBreak: isLunch,
        minutesRemaining: minsRem,
        minutesUntilNext: minsUntil,
        currentProgress: progress,
      );
    }

    // Look ahead up to 7 days for next scheduled class
    for (var offset = 1; offset <= 7; offset++) {
      final candidateWeekday = ((weekday - 1 + offset) % 7) + 1;
      if (!allowedDays.contains(candidateWeekday)) continue;
      final daySlots = slotsForDay(
        slots,
        dayOfWeek: candidateWeekday,
        selectedBatch: selectedBatch,
      ).where((s) => !s.isCancelled).toList();
      if (daySlots.isNotEmpty) {
        return TimetableLiveStatus(
          nextSlot: daySlots.first,
          nextSlotDayOfWeek: candidateWeekday,
          nextSlotDayLabel: offset == 1
              ? 'Tomorrow'
              : dayNamesShort[(candidateWeekday - 1).clamp(0, 5)],
          isLunchBreak: isLunch,
        );
      }
    }

    return TimetableLiveStatus(isLunchBreak: isLunch);
  }

  static List<TimetableCourseSummary> summarizeCourses(
    List<TimetableSlot> slots,
  ) {
    final map = <String, ({
      String code,
      String name,
      Set<String> faculties,
      int lec,
      int lab,
      TimetableSlotKind kind,
    })>{};

    for (final s in slots) {
      if (s.slotKind == TimetableSlotKind.free) continue;
      final codeKey = s.courseCode.trim().isNotEmpty
          ? normalizeCode(s.courseCode)
          : s.displayTitle.toUpperCase();
      final existing = map[codeKey];
      final facSet = <String>{
        if (existing != null) ...existing.faculties,
        if (s.facultyName.trim().isNotEmpty) s.facultyName.trim(),
      };
      final addHours = s.periodSpan;
      final isLab = s.slotKind == TimetableSlotKind.lab;
      map[codeKey] = (
        code: existing?.code.isNotEmpty == true
            ? existing!.code
            : (s.courseCode.trim().isNotEmpty ? s.courseCode.trim() : 'EVENT'),
        name: existing != null && existing.name.length >= s.displayTitle.length
            ? existing.name
            : s.displayTitle,
        faculties: facSet,
        lec: (existing?.lec ?? 0) + (isLab ? 0 : addHours),
        lab: (existing?.lab ?? 0) + (isLab ? addHours : 0),
        kind: existing?.kind ?? s.slotKind,
      );
    }

    final result = map.values
        .map(
          (e) => TimetableCourseSummary(
            courseCode: e.code,
            courseName: e.name,
            faculties: e.faculties.toList(),
            weeklyLectureHours: e.lec,
            weeklyLabHours: e.lab,
            slotKind: e.kind,
          ),
        )
        .toList();
    result.sort((a, b) => a.courseCode.compareTo(b.courseCode));
    return result;
  }
}
