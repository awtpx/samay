class SubjectComponent {
  const SubjectComponent({
    required this.id,
    required this.label,
    required this.attended,
    required this.conducted,
    required this.absent,
    required this.percentage,
  });

  final String id;
  final String label;
  final int attended;
  final int conducted;
  final int absent;
  final double percentage;

  factory SubjectComponent.fromJson(Map<String, dynamic> json) =>
      SubjectComponent(
        id: json['id']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
        attended: (json['attended'] as num?)?.toInt() ?? 0,
        conducted: (json['conducted'] as num?)?.toInt() ?? 0,
        absent: (json['absent'] as num?)?.toInt() ?? 0,
        percentage: (json['percentage'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'attended': attended,
    'conducted': conducted,
    'absent': absent,
    'percentage': percentage,
  };
}

class SubjectAttendance {
  const SubjectAttendance({
    required this.id,
    required this.code,
    required this.name,
    this.courseType,
    required this.attended,
    required this.conducted,
    required this.absent,
    required this.dutyLeave,
    required this.percentage,
    this.components,
  });

  final String id;
  final String code;
  final String name;
  final String? courseType;
  final int attended;
  final int conducted;
  final int absent;
  final int dutyLeave;
  final double percentage;
  final List<SubjectComponent>? components;

  factory SubjectAttendance.fromJson(Map<String, dynamic> json) {
    final rawComps = json['components'];
    return SubjectAttendance(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      courseType: json['courseType']?.toString(),
      attended: (json['attended'] as num?)?.toInt() ?? 0,
      conducted: (json['conducted'] as num?)?.toInt() ?? 0,
      absent: (json['absent'] as num?)?.toInt() ?? 0,
      dutyLeave: (json['dutyLeave'] as num?)?.toInt() ?? 0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0,
      components: rawComps is List
          ? rawComps
                .whereType<Map<String, dynamic>>()
                .map(SubjectComponent.fromJson)
                .toList()
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    if (courseType != null) 'courseType': courseType,
    'attended': attended,
    'conducted': conducted,
    'absent': absent,
    'dutyLeave': dutyLeave,
    'percentage': percentage,
    if (components != null)
      'components': components!.map((e) => e.toJson()).toList(),
  };
}

class AttendanceSnapshot {
  const AttendanceSnapshot({
    required this.userId,
    required this.portalUrl,
    required this.fetchedAt,
    this.semesterLabel,
    this.studentName,
    required this.overallAttended,
    required this.overallConducted,
    required this.overallPercentage,
    required this.subjects,
  });

  final String userId;
  final String portalUrl;
  final int fetchedAt;
  final String? semesterLabel;
  final String? studentName;
  final int overallAttended;
  final int overallConducted;
  final double overallPercentage;
  final List<SubjectAttendance> subjects;

  factory AttendanceSnapshot.fromJson(Map<String, dynamic> json) {
    final rawSubjects = json['subjects'];
    return AttendanceSnapshot(
      userId: json['userId']?.toString() ?? '',
      portalUrl:
          json['portalUrl']?.toString() ??
          'https://cue.christuniversity.in/main/attendence',
      fetchedAt: (json['fetchedAt'] as num?)?.toInt() ?? 0,
      semesterLabel: json['semesterLabel']?.toString(),
      studentName: json['studentName']?.toString(),
      overallAttended: (json['overallAttended'] as num?)?.toInt() ?? 0,
      overallConducted: (json['overallConducted'] as num?)?.toInt() ?? 0,
      overallPercentage:
          (json['overallPercentage'] as num?)?.toDouble() ?? 0,
      subjects: rawSubjects is List
          ? rawSubjects
                .whereType<Map<String, dynamic>>()
                .map(SubjectAttendance.fromJson)
                .toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'portalUrl': portalUrl,
    'fetchedAt': fetchedAt,
    if (semesterLabel != null) 'semesterLabel': semesterLabel,
    if (studentName != null) 'studentName': studentName,
    'overallAttended': overallAttended,
    'overallConducted': overallConducted,
    'overallPercentage': overallPercentage,
    'subjects': subjects.map((e) => e.toJson()).toList(),
  };
}

class SubjectSimDelta {
  const SubjectSimDelta({this.attend = 0, this.miss = 0});

  final int attend;
  final int miss;

  SubjectSimDelta copyWith({int? attend, int? miss}) => SubjectSimDelta(
    attend: attend ?? this.attend,
    miss: miss ?? this.miss,
  );
}

class GroupedSubjectComponent {
  const GroupedSubjectComponent({
    required this.simKey,
    required this.label,
    this.code,
    required this.effectiveAttended,
    required this.effectiveConducted,
    required this.effectiveAbsent,
    required this.percentage,
    required this.simAttendDelta,
    required this.simMissDelta,
  });

  final String simKey;
  final String label;
  final String? code;
  final int effectiveAttended;
  final int effectiveConducted;
  final int effectiveAbsent;
  final double percentage;
  final int simAttendDelta;
  final int simMissDelta;
}

class GroupedSubjectAttendance {
  const GroupedSubjectAttendance({
    required this.groupKey,
    required this.displayName,
    required this.codes,
    this.courseType,
    required this.attended,
    required this.conducted,
    required this.absent,
    required this.dutyLeave,
    required this.percentage,
    required this.components,
    required this.hasSimulation,
  });

  final String groupKey;
  final String displayName;
  final List<String> codes;
  final String? courseType;
  final int attended;
  final int conducted;
  final int absent;
  final int dutyLeave;
  final double percentage;
  final List<GroupedSubjectComponent> components;
  final bool hasSimulation;
}

class OverallEligibilityAdvice {
  const OverallEligibilityAdvice({
    required this.eligible,
    required this.percentage,
    required this.classesCanSkip,
    required this.classesToAttend,
    required this.message,
  });

  final bool eligible;
  final double percentage;
  final int classesCanSkip;
  final int classesToAttend;
  final String message;
}

enum JointSubjectStatus {
  eligible,
  barredSubject,
  blockedOverall,
  borderline,
}

class JointSubjectAdvice {
  const JointSubjectAdvice({
    required this.status,
    required this.canWriteExam,
    required this.subjectEligible,
    required this.overallEligible,
    required this.classesCanSkip,
    required this.classesToAttend,
    required this.subjectSkipBudget,
    required this.overallSkipBudget,
    required this.cappedByOverall,
    required this.badgeLabel,
    required this.message,
  });

  final JointSubjectStatus status;
  final bool canWriteExam;
  final bool subjectEligible;
  final bool overallEligible;
  final int classesCanSkip;
  final int classesToAttend;
  final int subjectSkipBudget;
  final int overallSkipBudget;
  final bool cappedByOverall;
  final String badgeLabel;
  final String message;
}

class ExamEligibilitySummary {
  const ExamEligibilitySummary({
    required this.overallEligible,
    required this.allSubjectsEligible,
    required this.eligibleCount,
    required this.totalCount,
    required this.overallAdvice,
    required this.eligibleSubjects,
    required this.barredSubjects,
    required this.statusHeadline,
    required this.statusDetail,
  });

  final bool overallEligible;
  final bool allSubjectsEligible;
  final int eligibleCount;
  final int totalCount;
  final OverallEligibilityAdvice overallAdvice;
  final List<GroupedSubjectAttendance> eligibleSubjects;
  final List<GroupedSubjectAttendance> barredSubjects;
  final String statusHeadline;
  final String statusDetail;
}

class CueCredentials {
  const CueCredentials({
    required this.username,
    required this.password,
    required this.savedAt,
  });

  final String username;
  final String password;
  final int savedAt;

  factory CueCredentials.fromJson(Map<String, dynamic> json) => CueCredentials(
    username: json['username']?.toString() ?? '',
    password: json['password']?.toString() ?? '',
    savedAt: (json['savedAt'] as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'username': username,
    'password': password,
    'savedAt': savedAt,
  };
}
