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

  static const List<TimetablePeriodDef> christDefaults = [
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
    this.semesterLabel = '2026-27 (EVEN SEM)',
    this.departmentName = 'Department of Sciences and Humanities',
    this.classTeacher = '',
    this.defaultRoomNo = '',
    this.batches = const ['E1', 'E2'],
    this.periodDefinitions = TimetablePeriodDef.christDefaults,
    this.sourceImageUrl,
    this.updatedAt,
  });

  final String roomId;
  final String semesterLabel;
  final String departmentName;
  final String classTeacher;
  final String defaultRoomNo;
  final List<String> batches;
  final List<TimetablePeriodDef> periodDefinitions;
  final String? sourceImageUrl;
  final String? updatedAt;

  List<TimetablePeriodDef> get orderedEntries =>
      [...periodDefinitions]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  List<TimetablePeriodDef> get teachingPeriods =>
      orderedEntries.where((p) => !p.isBreak && p.periodNumber > 0).toList();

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
          '2026-27 (EVEN SEM)',
      departmentName: json['department_name']?.toString() ??
          json['departmentName']?.toString() ??
          '',
      classTeacher: json['class_teacher']?.toString() ??
          json['classTeacher']?.toString() ??
          '',
      defaultRoomNo: json['default_room_no']?.toString() ??
          json['defaultRoomNo']?.toString() ??
          '',
      batches: batches.isEmpty ? const ['E1', 'E2'] : batches,
      periodDefinitions:
          defs.isEmpty ? TimetablePeriodDef.christDefaults : defs,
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
            .clamp(1, 4),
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

    if (weekday >= 1 && weekday <= 6) {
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

      for (final slot in todaySlots) {
        final timing = slotTiming(meta, slot);
        if (nowMinutes >= timing.startMinutes &&
            nowMinutes < timing.endMinutes) {
          currentSlot ??= slot;
          final total = (timing.endMinutes - timing.startMinutes).clamp(1, 600);
          minsRem = (timing.endMinutes - nowMinutes).clamp(0, total);
          progress = ((nowMinutes - timing.startMinutes) / total).clamp(0.0, 1.0);
        } else if (timing.startMinutes > nowMinutes) {
          nextToday ??= slot;
          minsUntil ??= timing.startMinutes - nowMinutes;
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
      if (candidateWeekday == 7) continue;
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

/// Real-world starter timetable preset modeled after CHRIST (Deemed to be University)
/// School of Engineering & Technology — CLASS: 1BTPHY E (2026-27 EVEN SEM).
class TimetablePresets {
  TimetablePresets._();

  static RoomTimetableMeta christ1BtphyEMeta(String roomId) =>
      RoomTimetableMeta(
        roomId: roomId,
        semesterLabel: '2026-27 (EVEN SEM)',
        departmentName: 'Department of Sciences and Humanities',
        classTeacher: 'Dr. Tanujit Biswas',
        defaultRoomNo: 'Block II • 1BTPHY E',
        batches: const ['E1', 'E2'],
        periodDefinitions: TimetablePeriodDef.christDefaults,
      );

  static List<TimetableSlot> christ1BtphyESlots(String roomId) => [
        // MONDAY
        TimetableSlot(
          id: 'seed-mon-1',
          roomId: roomId,
          dayOfWeek: 1,
          startPeriod: 1,
          periodSpan: 2,
          batch: 'ALL',
          slotKind: TimetableSlotKind.lab,
          courseCode: 'EG 235',
          courseName: 'ENGINEERING GRAPHICS LAB',
          facultyName: 'Dr Ramesha K & Dr Sajna Parimita Panigrahi',
          notes: 'Batch E1 & E2',
        ),
        TimetableSlot(
          id: 'seed-mon-3',
          roomId: roomId,
          dayOfWeek: 1,
          startPeriod: 3,
          courseCode: 'PH 232P',
          courseName: 'PHYSICS',
          facultyName: 'Dr. Tanujit Biswas',
        ),
        TimetableSlot(
          id: 'seed-mon-4',
          roomId: roomId,
          dayOfWeek: 1,
          startPeriod: 4,
          courseCode: 'EE 233P',
          courseName: 'BASIC ELECTRICAL',
          facultyName: 'Dr. Manikandan',
        ),
        TimetableSlot(
          id: 'seed-mon-5',
          roomId: roomId,
          dayOfWeek: 1,
          startPeriod: 5,
          periodSpan: 2,
          slotKind: TimetableSlotKind.activity,
          courseCode: 'TRN',
          courseName: 'Placement Training',
        ),

        // TUESDAY (Split Labs E1 & E2 on Period 1–2)
        TimetableSlot(
          id: 'seed-tue-1-e1',
          roomId: roomId,
          dayOfWeek: 2,
          startPeriod: 1,
          periodSpan: 2,
          batch: 'E1',
          slotKind: TimetableSlotKind.lab,
          courseCode: 'PH 232P',
          courseName: 'PHYSICS LAB',
          facultyName: 'Dr. Midhunlal P V & Dr. Aparna S',
        ),
        TimetableSlot(
          id: 'seed-tue-1-e2',
          roomId: roomId,
          dayOfWeek: 2,
          startPeriod: 1,
          periodSpan: 2,
          batch: 'E2',
          slotKind: TimetableSlotKind.lab,
          courseCode: 'EE 233P',
          courseName: 'BASICS ELECTRICAL ENGINEERING LAB',
          facultyName: 'Mr Haneesh K M + Dr Venkatswamy',
        ),
        TimetableSlot(
          id: 'seed-tue-3',
          roomId: roomId,
          dayOfWeek: 2,
          startPeriod: 3,
          courseCode: 'HOL 211',
          courseName: 'HOLISTIC EDUCATION',
        ),
        TimetableSlot(
          id: 'seed-tue-4',
          roomId: roomId,
          dayOfWeek: 2,
          startPeriod: 4,
          slotKind: TimetableSlotKind.activity,
          courseCode: 'MTG',
          courseName: 'MEETING',
        ),
        TimetableSlot(
          id: 'seed-tue-5',
          roomId: roomId,
          dayOfWeek: 2,
          startPeriod: 5,
          courseCode: 'MA 231',
          courseName: 'MATHEMATICS - II',
          facultyName: 'Dr. Manjunatha S',
        ),
        TimetableSlot(
          id: 'seed-tue-6',
          roomId: roomId,
          dayOfWeek: 2,
          startPeriod: 6,
          courseCode: 'CE 234P',
          courseName: 'BASICS OF CIVIL ENGG & ENGG MECHANICS',
          facultyName: 'Dr Beulah M',
        ),

        // WEDNESDAY
        TimetableSlot(
          id: 'seed-wed-1',
          roomId: roomId,
          dayOfWeek: 3,
          startPeriod: 1,
          courseCode: 'CE 234P',
          courseName: 'BASICS OF CIVIL',
          facultyName: 'Dr Beulah M',
        ),
        TimetableSlot(
          id: 'seed-wed-2',
          roomId: roomId,
          dayOfWeek: 3,
          startPeriod: 2,
          courseCode: 'CSE 234P',
          courseName: 'PYTHON PROGRAMMING',
        ),
        TimetableSlot(
          id: 'seed-wed-3',
          roomId: roomId,
          dayOfWeek: 3,
          startPeriod: 3,
          courseCode: 'MA 231',
          courseName: 'MATHEMATICS - II',
          facultyName: 'Dr. Manjunatha S',
        ),
        TimetableSlot(
          id: 'seed-wed-4',
          roomId: roomId,
          dayOfWeek: 3,
          startPeriod: 4,
          courseCode: 'PH 232P',
          courseName: 'PHYSICS',
          facultyName: 'Dr. Shilpashree S P',
        ),
        TimetableSlot(
          id: 'seed-wed-5',
          roomId: roomId,
          dayOfWeek: 3,
          startPeriod: 5,
          periodSpan: 2,
          slotKind: TimetableSlotKind.lab,
          courseCode: 'CSE 234P',
          courseName: 'PYTHON PROGRAMMING LAB',
          notes: 'Batch E1 & E2',
        ),

        // THURSDAY
        TimetableSlot(
          id: 'seed-thu-1',
          roomId: roomId,
          dayOfWeek: 4,
          startPeriod: 1,
          courseCode: 'EE 233P',
          courseName: 'BASIC ELECTRICAL',
          facultyName: 'Dr. Manikandan',
        ),
        TimetableSlot(
          id: 'seed-thu-2',
          roomId: roomId,
          dayOfWeek: 4,
          startPeriod: 2,
          courseCode: 'PH 232P',
          courseName: 'PHYSICS',
          facultyName: 'Dr. Shilpashree S P',
        ),
        TimetableSlot(
          id: 'seed-thu-3',
          roomId: roomId,
          dayOfWeek: 4,
          startPeriod: 3,
          courseCode: 'CE 234P',
          courseName: 'BASICS OF CIVIL',
          facultyName: 'Dr Beulah M',
        ),
        TimetableSlot(
          id: 'seed-thu-4',
          roomId: roomId,
          dayOfWeek: 4,
          startPeriod: 4,
          courseCode: 'MA 231',
          courseName: 'MATHEMATICS - II',
          facultyName: 'Dr. Manjunatha S',
        ),
        TimetableSlot(
          id: 'seed-thu-5',
          roomId: roomId,
          dayOfWeek: 4,
          startPeriod: 5,
          courseCode: 'CSE 234P',
          courseName: 'PYTHON PROGRAMMING',
        ),
        TimetableSlot(
          id: 'seed-thu-6',
          roomId: roomId,
          dayOfWeek: 4,
          startPeriod: 6,
          courseCode: 'EG 235',
          courseName: 'ENGINEERING GRAPHICS',
          facultyName: 'Dr Ramesha K',
        ),

        // FRIDAY (Split Labs E1 & E2 on Period 3–4)
        TimetableSlot(
          id: 'seed-fri-1',
          roomId: roomId,
          dayOfWeek: 5,
          startPeriod: 1,
          courseCode: 'EE 233P',
          courseName: 'BASIC ELECTRICAL',
          facultyName: 'Dr. Manikandan',
        ),
        TimetableSlot(
          id: 'seed-fri-2',
          roomId: roomId,
          dayOfWeek: 5,
          startPeriod: 2,
          courseCode: 'PH 232P',
          courseName: 'PHYSICS',
          facultyName: 'Dr. Tanujit Biswas',
        ),
        TimetableSlot(
          id: 'seed-fri-3-e1',
          roomId: roomId,
          dayOfWeek: 5,
          startPeriod: 3,
          periodSpan: 2,
          batch: 'E1',
          slotKind: TimetableSlotKind.lab,
          courseCode: 'EE 233P',
          courseName: 'BASICS ELECTRICAL LAB',
          facultyName: 'Dr. Tanujit Biswas & Dr. Aparna S',
        ),
        TimetableSlot(
          id: 'seed-fri-3-e2',
          roomId: roomId,
          dayOfWeek: 5,
          startPeriod: 3,
          periodSpan: 2,
          batch: 'E2',
          slotKind: TimetableSlotKind.lab,
          courseCode: 'PH 232P',
          courseName: 'PHYSICS LAB',
          facultyName: 'Dr Varaprasad + Dr Anusree',
        ),
        TimetableSlot(
          id: 'seed-fri-5',
          roomId: roomId,
          dayOfWeek: 5,
          startPeriod: 5,
          periodSpan: 2,
          slotKind: TimetableSlotKind.lab,
          courseCode: 'CE 234P',
          courseName: 'BASICS OF CIVIL ENGG & ENGINEERING LAB',
          facultyName: 'Dr Beulah M',
          notes: 'Batch E1 & E2',
        ),

        // SATURDAY
        TimetableSlot(
          id: 'seed-sat-1',
          roomId: roomId,
          dayOfWeek: 6,
          startPeriod: 1,
          courseCode: 'CE 234P',
          courseName: 'BASICS OF CIVIL',
          facultyName: 'Dr Beulah M',
        ),
        TimetableSlot(
          id: 'seed-sat-2',
          roomId: roomId,
          dayOfWeek: 6,
          startPeriod: 2,
          courseCode: 'MA 231',
          courseName: 'MATHEMATICS - II',
          facultyName: 'Dr. Manjunatha S',
        ),
        TimetableSlot(
          id: 'seed-sat-3',
          roomId: roomId,
          dayOfWeek: 6,
          startPeriod: 3,
          courseCode: 'EG 235',
          courseName: 'ENGINEERING GRAPHICS',
          facultyName: 'Dr Ramesha K',
        ),
        TimetableSlot(
          id: 'seed-sat-4',
          roomId: roomId,
          dayOfWeek: 6,
          startPeriod: 4,
          courseCode: 'EE 233P',
          courseName: 'BASIC ELECTRICAL',
          facultyName: 'Dr. Manikandan',
        ),
      ];
}
