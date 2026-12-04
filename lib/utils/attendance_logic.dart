import 'dart:convert';
import 'dart:math' as math;

import '../domain/models/attendance_models.dart';

const int overallEligibilityThreshold = 85;
const int subjectEligibilityThreshold = 75;
const int defaultAttendanceTarget = subjectEligibilityThreshold;
const int _maxAttendanceClasses = 20000;
const String defaultPortalUrl = 'https://cue.christuniversity.in/main/attendence';

double calculatePercentage(int attended, int conducted) {
  if (conducted <= 0) return 0;
  final pct = (math.max(0, attended) / conducted) * 100.0;
  return (pct * 100).round() / 100.0;
}

class ThresholdMetrics {
  const ThresholdMetrics({
    required this.eligible,
    required this.classesCanSkip,
    required this.classesToAttend,
  });

  final bool eligible;
  final int classesCanSkip;
  final int classesToAttend;
}

ThresholdMetrics getThresholdMetrics(
  int attended,
  int conducted,
  int thresholdPercent,
) {
  final safeAttended = math.max(0, attended);
  final safeConducted = math.max(0, conducted);
  final threshold = thresholdPercent.clamp(1, 99);

  if (safeConducted == 0) {
    return const ThresholdMetrics(
      eligible: true,
      classesCanSkip: 0,
      classesToAttend: 0,
    );
  }

  final isEligible = safeAttended * 100 >= threshold * safeConducted;
  if (isEligible) {
    var canSkip = math.max(
      0,
      ((safeAttended * 100) ~/ threshold) - safeConducted,
    );
    for (
      var i = 0;
      i < 2 && safeAttended * 100 >= threshold * (safeConducted + canSkip + 1);
      i += 1
    ) {
      canSkip += 1;
    }
    for (
      var i = 0;
      i < 2 &&
          canSkip > 0 &&
          safeAttended * 100 < threshold * (safeConducted + canSkip);
      i += 1
    ) {
      canSkip -= 1;
    }
    return ThresholdMetrics(
      eligible: true,
      classesCanSkip: canSkip,
      classesToAttend: 0,
    );
  }

  final denom = 100 - threshold;
  var mustAttend = math.max(
    1,
    ((threshold * safeConducted - safeAttended * 100) / denom).ceil(),
  );
  for (
    var i = 0;
    i < 2 &&
        (safeAttended + mustAttend) * 100 <
            threshold * (safeConducted + mustAttend);
    i += 1
  ) {
    mustAttend += 1;
  }
  for (
    var i = 0;
    i < 2 &&
        mustAttend > 1 &&
        (safeAttended + mustAttend - 1) * 100 >=
            threshold * (safeConducted + mustAttend - 1);
    i += 1
  ) {
    mustAttend -= 1;
  }
  return ThresholdMetrics(
    eligible: false,
    classesCanSkip: 0,
    classesToAttend: mustAttend,
  );
}

OverallEligibilityAdvice getOverallEligibilityAdvice(
  int attended,
  int conducted,
) {
  final safeAttended = math.max(0, attended);
  final safeConducted = math.max(0, conducted);

  if (safeConducted == 0) {
    return const OverallEligibilityAdvice(
      eligible: true,
      percentage: 0,
      classesCanSkip: 0,
      classesToAttend: 0,
      message: 'No classes yet',
    );
  }

  final percentage = calculatePercentage(safeAttended, safeConducted);
  final metrics = getThresholdMetrics(
    safeAttended,
    safeConducted,
    overallEligibilityThreshold,
  );

  if (metrics.eligible) {
    return OverallEligibilityAdvice(
      eligible: true,
      percentage: percentage,
      classesCanSkip: metrics.classesCanSkip,
      classesToAttend: 0,
      message: metrics.classesCanSkip > 0
          ? 'Skip buffer: ${metrics.classesCanSkip} overall'
          : 'At 85% edge — attend next',
    );
  }

  return OverallEligibilityAdvice(
    eligible: false,
    percentage: percentage,
    classesCanSkip: 0,
    classesToAttend: metrics.classesToAttend,
    message: 'Attend ${metrics.classesToAttend} overall for 85%',
  );
}

JointSubjectAdvice getSubjectJointAdvice(
  GroupedSubjectAttendance subject,
  int overallAttended,
  int overallConducted,
) {
  final subjectMetrics = getThresholdMetrics(
    subject.attended,
    subject.conducted,
    subjectEligibilityThreshold,
  );
  final overallAdvice = getOverallEligibilityAdvice(
    overallAttended,
    overallConducted,
  );

  if (subject.conducted == 0) {
    return JointSubjectAdvice(
      status: overallAdvice.eligible
          ? JointSubjectStatus.eligible
          : JointSubjectStatus.blockedOverall,
      canWriteExam: overallAdvice.eligible,
      subjectEligible: true,
      overallEligible: overallAdvice.eligible,
      classesCanSkip: 0,
      classesToAttend: 0,
      subjectSkipBudget: 0,
      overallSkipBudget: overallAdvice.classesCanSkip,
      cappedByOverall: false,
      badgeLabel: overallAdvice.eligible ? 'Eligible' : 'Hold',
      message: 'No classes yet',
    );
  }

  if (!overallAdvice.eligible) {
    if (!subjectMetrics.eligible) {
      return JointSubjectAdvice(
        status: JointSubjectStatus.barredSubject,
        canWriteExam: false,
        subjectEligible: false,
        overallEligible: false,
        classesCanSkip: 0,
        classesToAttend: subjectMetrics.classesToAttend,
        subjectSkipBudget: 0,
        overallSkipBudget: 0,
        cappedByOverall: false,
        badgeLabel: '<75%',
        message: 'Attend ${subjectMetrics.classesToAttend} for 75%',
      );
    }

    return JointSubjectAdvice(
      status: JointSubjectStatus.blockedOverall,
      canWriteExam: false,
      subjectEligible: true,
      overallEligible: false,
      classesCanSkip: 0,
      classesToAttend: 0,
      subjectSkipBudget: subjectMetrics.classesCanSkip,
      overallSkipBudget: 0,
      cappedByOverall: true,
      badgeLabel: 'Hold',
      message: 'Hold • Overall <85%',
    );
  }

  if (!subjectMetrics.eligible) {
    final k = subjectMetrics.classesToAttend;
    return JointSubjectAdvice(
      status: JointSubjectStatus.barredSubject,
      canWriteExam: false,
      subjectEligible: false,
      overallEligible: true,
      classesCanSkip: 0,
      classesToAttend: k,
      subjectSkipBudget: 0,
      overallSkipBudget: overallAdvice.classesCanSkip,
      cappedByOverall: false,
      badgeLabel: '<75%',
      message: 'Attend $k for 75%',
    );
  }

  final safeToSkip = math.min(
    subjectMetrics.classesCanSkip,
    overallAdvice.classesCanSkip,
  );
  final cappedByOverall =
      overallAdvice.classesCanSkip < subjectMetrics.classesCanSkip;

  if (safeToSkip <= 0) {
    return JointSubjectAdvice(
      status: JointSubjectStatus.borderline,
      canWriteExam: true,
      subjectEligible: true,
      overallEligible: true,
      classesCanSkip: 0,
      classesToAttend: 0,
      subjectSkipBudget: subjectMetrics.classesCanSkip,
      overallSkipBudget: overallAdvice.classesCanSkip,
      cappedByOverall: cappedByOverall,
      badgeLabel: 'Eligible',
      message: "On edge — don't skip",
    );
  }

  return JointSubjectAdvice(
    status: JointSubjectStatus.eligible,
    canWriteExam: true,
    subjectEligible: true,
    overallEligible: true,
    classesCanSkip: safeToSkip,
    classesToAttend: 0,
    subjectSkipBudget: subjectMetrics.classesCanSkip,
    overallSkipBudget: overallAdvice.classesCanSkip,
    cappedByOverall: cappedByOverall,
    badgeLabel: 'Eligible',
    message: cappedByOverall
        ? 'Skip $safeToSkip (85% cap)'
        : 'Skip up to $safeToSkip',
  );
}

ExamEligibilitySummary evaluateExamEligibility(
  List<GroupedSubjectAttendance> groupedSubjects,
  int overallAttended,
  int overallConducted,
) {
  final overallAdvice = getOverallEligibilityAdvice(
    overallAttended,
    overallConducted,
  );

  final barredSubjects = groupedSubjects
      .where(
        (s) =>
            s.conducted > 0 &&
            !getThresholdMetrics(
              s.attended,
              s.conducted,
              subjectEligibilityThreshold,
            ).eligible,
      )
      .toList();

  final eligibleSubjects = overallAdvice.eligible
      ? groupedSubjects
            .where(
              (s) =>
                  s.conducted == 0 ||
                  getThresholdMetrics(
                    s.attended,
                    s.conducted,
                    subjectEligibilityThreshold,
                  ).eligible,
            )
            .toList()
      : <GroupedSubjectAttendance>[];

  final totalCount = groupedSubjects.length;
  final eligibleCount = eligibleSubjects.length;
  final allSubjectsEligible = barredSubjects.isEmpty;

  String statusHeadline;
  String statusDetail;

  if (!overallAdvice.eligible) {
    statusHeadline = 'Blocked (Overall <85%)';
    statusDetail =
        'Need ${overallAdvice.classesToAttend} overall classes to unlock exams';
  } else if (allSubjectsEligible) {
    statusHeadline = 'All $totalCount Eligible';
    statusDetail = overallAdvice.classesCanSkip > 0
        ? 'Skip buffer: ${overallAdvice.classesCanSkip} classes'
        : 'At 85% edge — attend next';
  } else {
    statusHeadline = '$eligibleCount/$totalCount Eligible';
    statusDetail =
        '${barredSubjects.length} below 75% (barred for those only)';
  }

  return ExamEligibilitySummary(
    overallEligible: overallAdvice.eligible,
    allSubjectsEligible: allSubjectsEligible,
    eligibleCount: eligibleCount,
    totalCount: totalCount,
    overallAdvice: overallAdvice,
    eligibleSubjects: eligibleSubjects,
    barredSubjects: barredSubjects,
    statusHeadline: statusHeadline,
    statusDetail: statusDetail,
  );
}

String _detectComponentLabel(SubjectAttendance subject) {
  final haystack =
      '${subject.name} ${subject.code} ${subject.courseType ?? ''}'.toLowerCase();
  if (RegExp(r'\b(practical|prac|lab|laboratory|workshop)\b')
          .hasMatch(haystack) ||
      RegExp(r'[0-9][pl]$', caseSensitive: false)
          .hasMatch(subject.code.trim())) {
    return 'Practical';
  }
  return 'Theory';
}

({String groupKey, String displayName}) _resolveSplitRowGroupKey(
  SubjectAttendance subject,
) {
  final stripped = subject.name
      .replaceAll(
        RegExp(
          r'\((theory|practical|prac|lab|laboratory|t|p|l)\)',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(
        RegExp(
          r'[-–:\s]+(theory|practical|prac|lab|laboratory)$',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final displayName = stripped.isNotEmpty ? stripped : subject.name;
  return (
    groupKey: 'course:${displayName.toLowerCase()}',
    displayName: displayName,
  );
}

class _MutableBucket {
  _MutableBucket({
    required this.displayName,
    this.courseType,
    this.parentLevelSim,
  });

  final String displayName;
  final Set<String> codes = <String>{};
  final String? courseType;
  final List<GroupedSubjectComponent> components = [];
  GroupedSubjectComponent? parentLevelSim;
}

List<GroupedSubjectAttendance> groupSubjectsIntoAggregates(
  List<SubjectAttendance> subjects, [
  Map<String, SubjectSimDelta> simMap = const {},
]) {
  final buckets = <String, _MutableBucket>{};

  for (final subject in subjects) {
    final comps = subject.components;
    if (comps != null && comps.isNotEmpty) {
      final components = <GroupedSubjectComponent>[];
      for (var idx = 0; idx < comps.length; idx += 1) {
        final comp = comps[idx];
        final simKey = comp.id.isNotEmpty
            ? comp.id
            : '${subject.id}::comp::$idx';
        final sim = simMap[simKey] ?? const SubjectSimDelta();
        final effectiveAttended = math.max(0, comp.attended + sim.attend);
        final effectiveConducted = math.max(
          0,
          comp.conducted + sim.attend + sim.miss,
        );
        final effectiveAbsent = math.max(0, comp.absent + sim.miss);
        final pct = effectiveConducted > 0
            ? calculatePercentage(effectiveAttended, effectiveConducted)
            : comp.percentage;
        components.add(
          GroupedSubjectComponent(
            simKey: simKey,
            label: comp.label,
            code: subject.code.isNotEmpty ? subject.code : null,
            effectiveAttended: effectiveAttended,
            effectiveConducted: effectiveConducted,
            effectiveAbsent: effectiveAbsent,
            percentage: pct,
            simAttendDelta: sim.attend,
            simMissDelta: sim.miss,
          ),
        );
      }

      final deltaAttend = components.fold<int>(
        0,
        (s, c) => s + c.simAttendDelta,
      );
      final deltaMiss = components.fold<int>(0, (s, c) => s + c.simMissDelta);
      final totalAttended = math.max(
        0,
        subject.attended + subject.dutyLeave + deltaAttend,
      );
      final totalConducted = math.max(
        0,
        subject.conducted + deltaAttend + deltaMiss,
      );
      final totalAbsent = math.max(0, subject.absent + deltaMiss);
      final percentage = totalConducted > 0
          ? calculatePercentage(totalAttended, totalConducted)
          : subject.percentage;

      final bucket = _MutableBucket(
        displayName: subject.name,
        courseType: subject.courseType ?? 'Multiple Types',
        parentLevelSim: GroupedSubjectComponent(
          simKey: subject.id,
          label: subject.courseType ?? 'Course',
          code: subject.code.isNotEmpty ? subject.code : null,
          effectiveAttended: totalAttended,
          effectiveConducted: totalConducted,
          effectiveAbsent: totalAbsent,
          percentage: percentage,
          simAttendDelta: deltaAttend,
          simMissDelta: deltaMiss,
        ),
      );
      if (subject.code.isNotEmpty) bucket.codes.add(subject.code);
      bucket.components.addAll(components);
      buckets['parent:${subject.id}'] = bucket;
      continue;
    }

    final resolved = _resolveSplitRowGroupKey(subject);
    final sim = simMap[subject.id] ?? const SubjectSimDelta();
    final effectiveAttended = math.max(
      0,
      subject.attended + subject.dutyLeave + sim.attend,
    );
    final effectiveConducted = math.max(
      0,
      subject.conducted + sim.attend + sim.miss,
    );
    final effectiveAbsent = math.max(0, subject.absent + sim.miss);
    final componentPct = effectiveConducted > 0
        ? calculatePercentage(effectiveAttended, effectiveConducted)
        : subject.percentage;

    final bucket = buckets.putIfAbsent(
      resolved.groupKey,
      () => _MutableBucket(
        displayName: resolved.displayName,
        courseType: subject.courseType,
      ),
    );
    if (subject.code.isNotEmpty) bucket.codes.add(subject.code);
    bucket.components.add(
      GroupedSubjectComponent(
        simKey: subject.id,
        label: _detectComponentLabel(subject),
        code: subject.code.isNotEmpty ? subject.code : null,
        effectiveAttended: effectiveAttended,
        effectiveConducted: effectiveConducted,
        effectiveAbsent: effectiveAbsent,
        percentage: componentPct,
        simAttendDelta: sim.attend,
        simMissDelta: sim.miss,
      ),
    );
  }

  final grouped = <GroupedSubjectAttendance>[];
  for (final entry in buckets.entries) {
    final bucket = entry.value;
    if (bucket.parentLevelSim != null) {
      final p = bucket.parentLevelSim!;
      grouped.add(
        GroupedSubjectAttendance(
          groupKey: entry.key,
          displayName: bucket.displayName,
          codes: bucket.codes.toList(),
          courseType: bucket.courseType,
          attended: p.effectiveAttended,
          conducted: p.effectiveConducted,
          absent: p.effectiveAbsent,
          dutyLeave: 0,
          percentage: p.percentage,
          components: bucket.components,
          hasSimulation: p.simAttendDelta != 0 || p.simMissDelta != 0,
        ),
      );
      continue;
    }

    if (bucket.components.length > 1) {
      bucket.components.sort((a, b) {
        int rank(String l) => l.toLowerCase().contains('theory') ? 0 : 1;
        return rank(a.label) - rank(b.label);
      });
    }

    final totalAttended = bucket.components.fold<int>(
      0,
      (sum, c) => sum + c.effectiveAttended,
    );
    final totalConducted = bucket.components.fold<int>(
      0,
      (sum, c) => sum + c.effectiveConducted,
    );
    final totalAbsent = bucket.components.fold<int>(
      0,
      (sum, c) => sum + c.effectiveAbsent,
    );
    final hasSimulation = bucket.components.any(
      (c) => c.simAttendDelta != 0 || c.simMissDelta != 0,
    );
    final percentage = totalConducted > 0
        ? calculatePercentage(totalAttended, totalConducted)
        : (bucket.components.isNotEmpty
              ? bucket.components.first.percentage
              : 0.0);

    grouped.add(
      GroupedSubjectAttendance(
        groupKey: entry.key,
        displayName: bucket.displayName,
        codes: bucket.codes.toList(),
        courseType: bucket.components.length > 1
            ? 'Multiple Types'
            : bucket.courseType,
        attended: totalAttended,
        conducted: totalConducted,
        absent: totalAbsent,
        dutyLeave: 0,
        percentage: percentage,
        components: bucket.components,
        hasSimulation: hasSimulation,
      ),
    );
  }

  return grouped;
}

double? _toSafeNumber(dynamic value) {
  if (value is num && value.isFinite) return value.toDouble();
  if (value is String) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9.\-]'), '');
    if (cleaned.isEmpty) return null;
    final parsed = double.tryParse(cleaned);
    if (parsed != null && parsed.isFinite) return parsed;
  }
  return null;
}

int _clampAttendanceCount(num value) {
  if (!value.isFinite) return 0;
  return value.round().clamp(0, _maxAttendanceClasses);
}

String _toSafeString(dynamic value) {
  if (value is! String) return '';
  return value.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _sanitizePortalUrl(dynamic value) {
  final raw = _toSafeString(value);
  if (raw.isEmpty ||
      !RegExp(r'^https?://', caseSensitive: false).hasMatch(raw)) {
    return defaultPortalUrl;
  }
  final parsed = Uri.tryParse(raw);
  if (parsed != null &&
      (parsed.scheme == 'http' || parsed.scheme == 'https') &&
      parsed.host.isNotEmpty) {
    return parsed.toString();
  }
  return defaultPortalUrl;
}

AttendanceSnapshot? normalizeAttendanceSnapshot(
  Map<String, dynamic> raw,
  String userId,
) {
  final rawSubjects = raw['subjects'] is List
      ? raw['subjects'] as List<dynamic>
      : const <dynamic>[];
  final subjects = <SubjectAttendance>[];
  final seenKeys = <String>{};

  for (var i = 0; i < rawSubjects.length; i += 1) {
    final item = rawSubjects[i];
    if (item is! Map) continue;

    final rawName = _toSafeString(item['name']);
    final rawCode = _toSafeString(item['code']);
    final courseType = _toSafeString(item['courseType']);
    final name = rawName.isNotEmpty ? rawName : rawCode;
    if (name.isEmpty) continue;
    if (RegExp(r'^[↳└├]').hasMatch(name)) continue;

    final conductedVal = _toSafeNumber(item['conducted']);
    final attendedVal = _toSafeNumber(item['attended']);
    final absentVal = _toSafeNumber(item['absent']);
    final dutyVal = _toSafeNumber(item['dutyLeave']) ?? 0;
    final pctVal = _toSafeNumber(item['percentage']);

    if (conductedVal == null && attendedVal == null && pctVal == null) {
      continue;
    }

    final conducted = _clampAttendanceCount(conductedVal ?? 0);
    final attended = _clampAttendanceCount(attendedVal ?? 0);
    final dutyLeave = _clampAttendanceCount(dutyVal);
    final absent = _clampAttendanceCount(
      absentVal ?? math.max(0, conducted - attended),
    );
    final effectiveAttended = attended + dutyLeave;
    final percentage = conducted > 0
        ? calculatePercentage(effectiveAttended, conducted)
        : (pctVal ?? 0).clamp(0, 100).toDouble();

    final dedupeKey = '${rawCode.toLowerCase()}::${name.toLowerCase()}';
    if (seenKeys.contains(dedupeKey)) continue;
    seenKeys.add(dedupeKey);

    final rawComponents = item['components'] is List
        ? item['components'] as List<dynamic>
        : const <dynamic>[];
    final components = <SubjectComponent>[];
    for (var c = 0; c < rawComponents.length; c += 1) {
      final comp = rawComponents[c];
      if (comp is! Map) continue;
      final compLabel = _toSafeString(comp['label']);
      final compCond = _clampAttendanceCount(
        _toSafeNumber(comp['conducted']) ?? 0,
      );
      final compAtt = _clampAttendanceCount(
        _toSafeNumber(comp['attended']) ?? 0,
      );
      final compAbs = _clampAttendanceCount(
        _toSafeNumber(comp['absent']) ?? math.max(0, compCond - compAtt),
      );
      final compPct = compCond > 0
          ? calculatePercentage(compAtt, compCond)
          : (_toSafeNumber(comp['percentage']) ?? 0).clamp(0, 100).toDouble();
      components.add(
        SubjectComponent(
          id: '${rawCode.isNotEmpty ? rawCode : 'course-$i'}::comp-$c',
          label: compLabel.isNotEmpty ? compLabel : 'Part ${c + 1}',
          attended: compAtt,
          conducted: compCond,
          absent: compAbs,
          percentage: compPct,
        ),
      );
    }

    subjects.add(
      SubjectAttendance(
        id: rawCode.isNotEmpty ? '$rawCode-$i' : 'course-$i',
        code: rawCode,
        name: name,
        courseType: courseType.isNotEmpty ? courseType : null,
        attended: attended,
        conducted: conducted,
        absent: absent,
        dutyLeave: dutyLeave,
        percentage: percentage,
        components: components.isNotEmpty ? components : null,
      ),
    );
  }

  if (subjects.isEmpty) return null;

  final summedConducted = subjects.fold<int>(0, (s, e) => s + e.conducted);
  final summedAttended = subjects.fold<int>(
    0,
    (s, e) => s + e.attended + e.dutyLeave,
  );

  final overallConducted = _clampAttendanceCount(
    _toSafeNumber(raw['overallConducted']) ?? summedConducted,
  );
  final overallAttended = _clampAttendanceCount(
    _toSafeNumber(raw['overallAttended']) ?? summedAttended,
  );
  final overallPercentage = overallConducted > 0
      ? calculatePercentage(overallAttended, overallConducted)
      : (_toSafeNumber(raw['overallPercentage']) ?? 0)
          .clamp(0, 100)
          .toDouble();

  final sem = _toSafeString(raw['semesterLabel']);
  final stu = _toSafeString(raw['studentName']);

  return AttendanceSnapshot(
    userId: userId,
    portalUrl: _sanitizePortalUrl(raw['portalUrl']),
    fetchedAt: DateTime.now().millisecondsSinceEpoch,
    semesterLabel: sem.isNotEmpty ? sem : null,
    studentName: stu.isNotEmpty ? stu : null,
    overallAttended: overallAttended,
    overallConducted: overallConducted,
    overallPercentage: overallPercentage,
    subjects: subjects,
  );
}

AttendanceSnapshot? parseManualAttendanceInput(String input, String userId) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
    try {
      final parsed = jsonDecode(trimmed);
      if (parsed is List) {
        return normalizeAttendanceSnapshot({'subjects': parsed}, userId);
      }
      if (parsed is Map<String, dynamic>) {
        return normalizeAttendanceSnapshot(parsed, userId);
      }
    } catch (_) {}
  }

  final lines = trimmed
      .split(RegExp(r'\r?\n'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty);

  final subjects = <Map<String, dynamic>>[];

  for (final line in lines) {
    final parts = line
        .split(RegExp(r'\t|,|\|'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length < 3) continue;

    final ratioIdx = parts.indexWhere(
      (p) => RegExp(r'^\d+\s*/\s*\d+$').hasMatch(p),
    );
    if (ratioIdx != -1) {
      final split = parts[ratioIdx].split('/').map((s) => s.trim()).toList();
      final labelParts = parts.sublist(0, ratioIdx);
      if (labelParts.isEmpty) continue;
      subjects.add({
        'code': labelParts.length > 1 ? labelParts.first : '',
        'name': labelParts.length > 1
            ? labelParts.sublist(1).join(' ')
            : labelParts.first,
        'attended': int.tryParse(split[0]) ?? 0,
        'conducted': int.tryParse(split[1]) ?? 0,
      });
      continue;
    }

    final numericIndices = <int>[];
    for (var i = 0; i < parts.length; i += 1) {
      if (RegExp(r'^\d+(?:\.\d+)?%?$').hasMatch(parts[i])) {
        numericIndices.add(i);
      }
    }
    if (numericIndices.length >= 2) {
      final firstNumIdx = numericIndices.first;
      final labelParts = parts.sublist(0, firstNumIdx);
      if (labelParts.isEmpty) continue;
      final nums = numericIndices
          .map((idx) => double.tryParse(parts[idx].replaceAll('%', '')))
          .whereType<double>()
          .toList();
      if (nums.length >= 2) {
        final a = nums[0].round();
        final b = nums[1].round();
        subjects.add({
          'code': labelParts.length > 1 ? labelParts.first : '',
          'name': labelParts.length > 1
              ? labelParts.sublist(1).join(' ')
              : labelParts.first,
          'attended': math.min(a, b),
          'conducted': math.max(a, b),
        });
      }
    }
  }

  if (subjects.isEmpty) return null;
  return normalizeAttendanceSnapshot(
    {'portalUrl': defaultPortalUrl, 'subjects': subjects},
    userId,
  );
}
