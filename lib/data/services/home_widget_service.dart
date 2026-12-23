import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/academic_models.dart';
import '../../domain/models/attendance_models.dart';
import '../../domain/models/timetable_models.dart';
import '../../utils/attendance_logic.dart';

/// Builds the JSON snapshot persisted for [SamayHomeWidgetProvider] and
/// [SamayTimetableWidgetProvider].
String buildHomeWidgetPayloadJson({
  required bool signedIn,
  required List<DeadlineItem> deadlines,
  AttendanceSnapshot? attendanceSnapshot,
  RoomTimetableMeta? timetableMeta,
  List<TimetableSlot> timetableSlots = const [],
  String preferredBatch = 'ALL',
  int? nowMs,
}) {
  final currentMs = nowMs ?? DateTime.now().millisecondsSinceEpoch;

  final active = deadlines
      .where((d) => !d.completed && d.dueAt > currentMs)
      .toList()
    ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

  final serializedDeadlines = active
      .take(5)
      .map(
        (d) => {
          'id': d.id,
          'title': d.title,
          'courseCode': d.courseCode,
          'dueAt': d.dueAt,
          'completed': d.completed,
        },
      )
      .toList();

  var attendanceSynced = false;
  var overallPct = 0.0;
  var overallAttended = 0;
  var overallConducted = 0;
  var below75Count = 0;

  if (attendanceSnapshot != null) {
    attendanceSynced = true;
    overallAttended = attendanceSnapshot.overallAttended;
    overallConducted = attendanceSnapshot.overallConducted;
    overallPct = overallConducted > 0
        ? calculatePercentage(overallAttended, overallConducted)
        : attendanceSnapshot.overallPercentage;

    final grouped = groupSubjectsIntoAggregates(attendanceSnapshot.subjects);
    below75Count = grouped
        .where(
          (g) =>
              g.conducted > 0 &&
              !getThresholdMetrics(
                g.attended,
                g.conducted,
                subjectEligibilityThreshold,
              ).eligible,
        )
        .length;
  }

  final normBatch = preferredBatch.trim().isEmpty
      ? 'ALL'
      : preferredBatch.trim().toUpperCase();
  final resolvedMeta = timetableMeta ?? const RoomTimetableMeta(roomId: '');

  Map<String, dynamic>? nextClassJson;
  var serializedPeriods = <Map<String, dynamic>>[];
  var serializedSlots = <Map<String, dynamic>>[];

  if (signedIn) {
    serializedPeriods = resolvedMeta.orderedEntries
        .map(
          (p) => {
            'periodNumber': p.periodNumber,
            'label': p.label.trim(),
            'startTime': p.startTime,
            'endTime': p.endTime,
            'startMinutes': p.startMinutes,
            'endMinutes': p.endMinutes,
            'timeRange': p.formattedRange,
            'isBreak': p.isBreak,
          },
        )
        .toList();

    final matchingSlots = timetableSlots
        .where(
          (s) =>
              s.slotKind != TimetableSlotKind.free &&
              !s.isCancelled &&
              s.matchesBatch(normBatch),
        )
        .toList()
      ..sort((a, b) {
        final dayCmp = a.dayOfWeek.compareTo(b.dayOfWeek);
        if (dayCmp != 0) return dayCmp;
        final periodCmp = a.startPeriod.compareTo(b.startPeriod);
        if (periodCmp != 0) return periodCmp;
        return a.batch.compareTo(b.batch);
      });

    serializedSlots = matchingSlots.map((slot) {
      final timing = TimetableScheduleHelper.slotTiming(resolvedMeta, slot);
      final startDef = resolvedMeta.periodByNumber(slot.startPeriod);
      final startLabel = startDef != null
          ? TimetablePeriodDef.format12Hour(startDef.startTime)
          : 'P${slot.startPeriod}';
      final attMatch = TimetableScheduleHelper.findAttendanceMatch(
        slot.courseCode,
        attendanceSnapshot,
      );
      final hasAtt = attMatch != null && attMatch.conducted > 0;
      final attPct = hasAtt
          ? calculatePercentage(attMatch.attended, attMatch.conducted)
          : null;
      final attEligible = hasAtt
          ? getThresholdMetrics(
              attMatch.attended,
              attMatch.conducted,
              subjectEligibilityThreshold,
            ).eligible
          : null;

      return <String, dynamic>{
        'id': slot.id,
        'dayOfWeek': slot.dayOfWeek,
        'startPeriod': slot.startPeriod,
        'endPeriod': slot.endPeriod,
        'periodSpan': slot.periodSpan,
        'batch': slot.batch,
        'slotKind': slot.slotKind.wireValue,
        'courseCode': slot.courseCode.trim(),
        'title': slot.displayTitle,
        'facultyName': slot.facultyName.trim(),
        'room': slot.effectiveRoom(resolvedMeta).trim(),
        'startMinutes': timing.startMinutes,
        'endMinutes': timing.endMinutes,
        'startLabel': startLabel,
        'timeRange': timing.formattedRange,
        if (attPct != null)
          'attendancePct': double.parse(attPct.toStringAsFixed(1)),
        if (attEligible != null) 'attendanceEligible': attEligible,
      };
    }).toList();

    if (matchingSlots.isNotEmpty) {
      final nowDt = DateTime.fromMillisecondsSinceEpoch(currentMs);
      final live = TimetableScheduleHelper.resolveLiveStatus(
        now: nowDt,
        meta: resolvedMeta,
        slots: timetableSlots,
        selectedBatch: normBatch,
      );
      final slot = live.currentSlot ?? live.nextSlot;
      if (slot != null) {
        final timing = TimetableScheduleHelper.slotTiming(resolvedMeta, slot);
        nextClassJson = {
          'isNow': live.currentSlot != null,
          'dayLabel': live.currentSlot != null ? 'Now' : live.nextSlotDayLabel,
          'courseCode': slot.courseCode,
          'courseName': slot.displayTitle,
          'facultyName': slot.facultyName,
          'room': slot.effectiveRoom(resolvedMeta),
          'timeRange': timing.formattedRange,
        };
      }
    }
  }

  final timetableJson = <String, dynamic>{
    'hasSchedule': signedIn && serializedSlots.isNotEmpty,
    'preferredBatch': normBatch,
    'semesterLabel': signedIn ? resolvedMeta.semesterLabel.trim() : '',
    'departmentName': signedIn ? resolvedMeta.departmentName.trim() : '',
    'defaultRoomNo': signedIn ? resolvedMeta.defaultRoomNo.trim() : '',
    'workingDays': signedIn
        ? resolvedMeta.normalizedWorkingDays
        : const <int>[1, 2, 3, 4, 5, 6],
    'periods': serializedPeriods,
    'slots': serializedSlots,
  };

  return jsonEncode({
    'signedIn': signedIn,
    'attendanceSynced': attendanceSynced,
    'overallPct': overallPct,
    'overallAttended': overallAttended,
    'overallConducted': overallConducted,
    'below75Count': below75Count,
    'updatedAt': currentMs,
    'deadlines': serializedDeadlines,
    if (nextClassJson != null) 'nextClass': nextClassJson,
    'timetable': timetableJson,
  });
}

class HomeWidgetService {
  static const MethodChannel _channel = MethodChannel(
    'fastanchor.samay/home_widget',
  );

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> updateWidgetSnapshot(String payloadJson) async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('updateWidgetSnapshot', {
            'snapshotJson': payloadJson,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<String> requestPinWidget({String widgetType = 'summary'}) async {
    if (!isSupported) return 'unsupported';
    try {
      return await _channel.invokeMethod<String>('requestPinWidget', {
            'widgetType': widgetType,
          }) ??
          'unsupported';
    } catch (_) {
      return 'error';
    }
  }

  Future<String?> consumeLaunchRoute() async {
    if (!isSupported) return null;
    try {
      final raw = await _channel.invokeMethod<String>('consumeLaunchRoute');
      if (raw == null || raw.trim().isEmpty) return null;
      return raw.trim();
    } catch (_) {
      return null;
    }
  }
}
