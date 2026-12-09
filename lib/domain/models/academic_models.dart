import 'dart:convert';

import 'avatar_models.dart';

export 'avatar_models.dart';
export 'dm_models.dart';

/// Role of a Samay user within a classroom.
enum UserRole {
  student('student'),
  crFaculty('cr_faculty'),
  admin('admin');

  const UserRole(this.wireValue);
  final String wireValue;

  static UserRole fromWire(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'admin':
        return UserRole.admin;
      case 'cr_faculty':
        return UserRole.crFaculty;
      default:
        return UserRole.student;
    }
  }

  String get displayLabel {
    switch (this) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.crFaculty:
        return 'CR';
      case UserRole.student:
        return 'Student';
    }
  }
}

enum UploaderRole {
  faculty('Faculty'),
  cr('CR');

  const UploaderRole(this.wireValue);
  final String wireValue;

  static UploaderRole fromWire(String? raw) {
    return raw?.trim().toUpperCase() == 'CR'
        ? UploaderRole.cr
        : UploaderRole.faculty;
  }
}

enum DeadlineType {
  assignment('Assignment'),
  lab('Lab'),
  exam('Exam'),
  quiz('Quiz');

  const DeadlineType(this.wireValue);
  final String wireValue;

  static DeadlineType fromWire(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'lab':
        return DeadlineType.lab;
      case 'exam':
        return DeadlineType.exam;
      case 'quiz':
        return DeadlineType.quiz;
      default:
        return DeadlineType.assignment;
    }
  }
}

enum AssetCategory {
  lectureNotes('Lecture Notes'),
  labManuals('Lab Manuals'),
  pyqs('PYQs'),
  assignments('Assignments');

  const AssetCategory(this.wireValue);
  final String wireValue;

  static AssetCategory fromWire(String? raw) {
    switch (raw?.trim()) {
      case 'Lab Manuals':
        return AssetCategory.labManuals;
      case 'PYQs':
        return AssetCategory.pyqs;
      case 'Assignments':
        return AssetCategory.assignments;
      default:
        return AssetCategory.lectureNotes;
    }
  }
}

enum AssetFileType {
  pdf('PDF'),
  zip('ZIP'),
  docx('DOCX'),
  ppt('PPT'),
  video('VIDEO'),
  image('IMAGE'),
  file('FILE');

  const AssetFileType(this.wireValue);
  final String wireValue;

  static AssetFileType fromWire(String? raw) {
    switch (raw?.trim().toUpperCase()) {
      case 'PDF':
        return AssetFileType.pdf;
      case 'ZIP':
        return AssetFileType.zip;
      case 'DOCX':
        return AssetFileType.docx;
      case 'PPT':
        return AssetFileType.ppt;
      case 'VIDEO':
        return AssetFileType.video;
      case 'IMAGE':
        return AssetFileType.image;
      default:
        return AssetFileType.file;
    }
  }
}

enum AdminPopupSeverity {
  info('info'),
  important('important'),
  urgent('urgent');

  const AdminPopupSeverity(this.wireValue);
  final String wireValue;

  static AdminPopupSeverity fromWire(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'urgent':
        return AdminPopupSeverity.urgent;
      case 'important':
        return AdminPopupSeverity.important;
      default:
        return AdminPopupSeverity.info;
    }
  }
}

AssetFileType inferFileTypeFromFile(String? fileName, [String? mimeType]) {
  final lowerName = (fileName ?? '').trim().toLowerCase();
  final lowerMime = (mimeType ?? '').trim().toLowerCase();

  if (lowerName.endsWith('.pdf') || lowerMime == 'application/pdf') {
    return AssetFileType.pdf;
  }
  if (lowerName.endsWith('.zip') ||
      lowerName.endsWith('.rar') ||
      lowerName.endsWith('.7z') ||
      lowerMime.contains('zip')) {
    return AssetFileType.zip;
  }
  if (lowerName.endsWith('.ppt') ||
      lowerName.endsWith('.pptx') ||
      lowerName.endsWith('.pps') ||
      lowerName.endsWith('.ppsx') ||
      lowerName.endsWith('.pot') ||
      lowerName.endsWith('.potx') ||
      lowerName.endsWith('.odp') ||
      lowerName.endsWith('.otp') ||
      lowerName.endsWith('.key') ||
      lowerName.endsWith('.gslides') ||
      lowerMime.contains('presentation') ||
      lowerMime.contains('powerpoint') ||
      lowerMime.contains('keynote')) {
    return AssetFileType.ppt;
  }
  if (lowerName.endsWith('.mp4') ||
      lowerName.endsWith('.m4v') ||
      lowerName.endsWith('.mov') ||
      lowerName.endsWith('.mkv') ||
      lowerName.endsWith('.webm') ||
      lowerName.endsWith('.avi') ||
      lowerName.endsWith('.3gp') ||
      lowerName.endsWith('.wmv') ||
      lowerName.endsWith('.flv') ||
      lowerName.endsWith('.mpeg') ||
      lowerName.endsWith('.mpg') ||
      lowerName.endsWith('.ts') ||
      lowerMime.startsWith('video/')) {
    return AssetFileType.video;
  }
  if (lowerName.endsWith('.png') ||
      lowerName.endsWith('.jpg') ||
      lowerName.endsWith('.jpeg') ||
      lowerName.endsWith('.webp') ||
      lowerName.endsWith('.gif') ||
      lowerName.endsWith('.heic') ||
      lowerName.endsWith('.heif') ||
      lowerName.endsWith('.bmp') ||
      lowerName.endsWith('.svg') ||
      lowerName.endsWith('.avif') ||
      lowerName.endsWith('.tiff') ||
      lowerName.endsWith('.tif') ||
      lowerMime.startsWith('image/')) {
    return AssetFileType.image;
  }
  if (lowerName.endsWith('.doc') ||
      lowerName.endsWith('.docx') ||
      lowerMime.contains('wordprocessingml') ||
      lowerMime == 'application/msword') {
    return AssetFileType.docx;
  }
  return AssetFileType.file;
}

String inferMimeTypeFromAsset(AssetFileType fileType, [String? fileNameOrUrl]) {
  final lower = (fileNameOrUrl ?? '').split('?').first.trim().toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.zip')) return 'application/zip';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  if (lower.endsWith('.doc')) return 'application/msword';
  if (lower.endsWith('.pptx') ||
      lower.endsWith('.ppsx') ||
      lower.endsWith('.potx')) {
    return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
  }
  if (lower.endsWith('.ppt') ||
      lower.endsWith('.pps') ||
      lower.endsWith('.pot')) {
    return 'application/vnd.ms-powerpoint';
  }
  if (lower.endsWith('.odp')) {
    return 'application/vnd.oasis.opendocument.presentation';
  }
  if (lower.endsWith('.key')) return 'application/vnd.apple.keynote';
  if (lower.endsWith('.mp4') || lower.endsWith('.m4v')) return 'video/mp4';
  if (lower.endsWith('.mov')) return 'video/quicktime';
  if (lower.endsWith('.mkv')) return 'video/x-matroska';
  if (lower.endsWith('.webm')) return 'video/webm';
  if (lower.endsWith('.avi')) return 'video/x-msvideo';
  if (lower.endsWith('.3gp')) return 'video/3gpp';
  if (lower.endsWith('.wmv')) return 'video/x-ms-wmv';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.heic') || lower.endsWith('.heif')) return 'image/heic';
  if (lower.endsWith('.bmp')) return 'image/bmp';
  if (lower.endsWith('.svg')) return 'image/svg+xml';
  if (lower.endsWith('.avif')) return 'image/avif';
  if (lower.endsWith('.xlsx')) {
    return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  }
  if (lower.endsWith('.xls')) return 'application/vnd.ms-excel';
  if (lower.endsWith('.csv')) return 'text/csv';
  if (lower.endsWith('.txt')) return 'text/plain';

  switch (fileType) {
    case AssetFileType.pdf:
      return 'application/pdf';
    case AssetFileType.zip:
      return 'application/zip';
    case AssetFileType.docx:
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    case AssetFileType.ppt:
      return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    case AssetFileType.video:
      return 'video/mp4';
    case AssetFileType.image:
      return 'image/jpeg';
    case AssetFileType.file:
      return '*/*';
  }
}

class ReminderPrefs {
  const ReminderPrefs({
    this.before24h = true,
    this.before2h = true,
    this.instantAssetAlerts = true,
    this.quietHoursEnabled = false,
    this.quietHoursStart = '23:00',
    this.quietHoursEnd = '07:00',
    this.notificationSound = 'samay_chime',
    this.customSoundUri = '',
    this.customSoundName = '',
  });

  final bool before24h;
  final bool before2h;
  final bool instantAssetAlerts;
  final bool quietHoursEnabled;
  final String quietHoursStart;
  final String quietHoursEnd;
  final String notificationSound;
  final String customSoundUri;
  final String customSoundName;

  static const ReminderPrefs defaults = ReminderPrefs();

  static const Set<String> validSounds = {
    'samay_chime',
    'samay_bell',
    'samay_pulse',
    'samay_soft',
    'default',
    'silent',
    'custom',
  };

  factory ReminderPrefs.fromJson(Map<String, dynamic>? raw) {
    if (raw == null) return defaults;
    final rawSound = raw['notificationSound']?.toString() ?? 'samay_chime';
    final rawUri = raw['customSoundUri']?.toString().trim() ?? '';
    final normalizedSound = validSounds.contains(rawSound)
        ? (rawSound == 'custom' && rawUri.isEmpty ? 'samay_chime' : rawSound)
        : 'samay_chime';

    return ReminderPrefs(
      before24h: raw['before24h'] is bool ? raw['before24h'] as bool : true,
      before2h: raw['before2h'] is bool ? raw['before2h'] as bool : true,
      instantAssetAlerts: raw['instantAssetAlerts'] is bool
          ? raw['instantAssetAlerts'] as bool
          : true,
      quietHoursEnabled: raw['quietHoursEnabled'] is bool
          ? raw['quietHoursEnabled'] as bool
          : false,
      quietHoursStart: _normalizeTimeString(
        raw['quietHoursStart']?.toString(),
        '23:00',
      ),
      quietHoursEnd: _normalizeTimeString(
        raw['quietHoursEnd']?.toString(),
        '07:00',
      ),
      notificationSound: normalizedSound,
      customSoundUri: rawUri,
      customSoundName: raw['customSoundName']?.toString().trim() ?? '',
    );
  }

  static String _normalizeTimeString(String? raw, String fallback) {
    if (raw == null) return fallback;
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(raw.trim());
    if (match == null) return fallback;
    final hh = int.tryParse(match.group(1)!) ?? -1;
    final mm = int.tryParse(match.group(2)!) ?? -1;
    if (hh < 0 || hh > 23 || mm < 0 || mm > 59) return fallback;
    return '${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
    'before24h': before24h,
    'before2h': before2h,
    'instantAssetAlerts': instantAssetAlerts,
    'quietHoursEnabled': quietHoursEnabled,
    'quietHoursStart': quietHoursStart,
    'quietHoursEnd': quietHoursEnd,
    'notificationSound': notificationSound,
    'customSoundUri': customSoundUri,
    'customSoundName': customSoundName,
  };

  ReminderPrefs copyWith({
    bool? before24h,
    bool? before2h,
    bool? instantAssetAlerts,
    bool? quietHoursEnabled,
    String? quietHoursStart,
    String? quietHoursEnd,
    String? notificationSound,
    String? customSoundUri,
    String? customSoundName,
  }) {
    return ReminderPrefs(
      before24h: before24h ?? this.before24h,
      before2h: before2h ?? this.before2h,
      instantAssetAlerts: instantAssetAlerts ?? this.instantAssetAlerts,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      notificationSound: notificationSound ?? this.notificationSound,
      customSoundUri: customSoundUri ?? this.customSoundUri,
      customSoundName: customSoundName ?? this.customSoundName,
    );
  }
}

class ClassRoom {
  const ClassRoom({
    required this.id,
    required this.roomName,
    required this.semesterBadge,
    required this.secretCode,
    required this.createdAt,
    this.university = '',
    this.department = '',
    this.section = '',
    this.classTeacher = '',
  });

  final String id;
  final String roomName;
  final String semesterBadge;
  final String secretCode;
  final String createdAt;
  final String university;
  final String department;
  final String section;
  final String classTeacher;

  /// Generates default split lab batches from section (e.g., "E" -> ["E1", "E2"]).
  List<String> get defaultBatchesFromSection {
    final clean = section.trim().toUpperCase();
    if (clean.isEmpty) return const ['B1', 'B2'];
    if (clean.length <= 3) return ['${clean}1', '${clean}2'];
    return const ['B1', 'B2'];
  }

  String get institutionLine {
    final parts = <String>[
      if (university.trim().isNotEmpty) university.trim(),
      if (department.trim().isNotEmpty) department.trim(),
      if (section.trim().isNotEmpty) 'Section ${section.trim().toUpperCase()}',
    ];
    return parts.join(' • ');
  }

  factory ClassRoom.fromJson(Map<String, dynamic> json) => ClassRoom(
    id: json['id']?.toString() ?? '',
    roomName: json['room_name']?.toString() ?? json['roomName']?.toString() ?? '',
    semesterBadge:
        json['semester_badge']?.toString() ??
        json['semesterBadge']?.toString() ??
        '',
    secretCode:
        json['secret_code']?.toString() ?? json['secretCode']?.toString() ?? '',
    createdAt:
        json['created_at']?.toString() ?? json['createdAt']?.toString() ?? '',
    university: json['university']?.toString() ?? '',
    department: json['department']?.toString() ?? '',
    section: json['section']?.toString() ?? '',
    classTeacher:
        json['class_teacher']?.toString() ??
        json['classTeacher']?.toString() ??
        '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'roomName': roomName,
    'semesterBadge': semesterBadge,
    'secretCode': secretCode,
    'createdAt': createdAt,
    if (university.isNotEmpty) 'university': university,
    if (department.isNotEmpty) 'department': department,
    if (section.isNotEmpty) 'section': section,
    if (classTeacher.isNotEmpty) 'classTeacher': classTeacher,
  };
}

class RoomParticipant {
  const RoomParticipant({
    required this.id,
    required this.fullName,
    required this.rollNumber,
    required this.email,
    required this.role,
    required this.roomId,
  });

  final String id;
  final String fullName;
  final String rollNumber;
  final String email;
  final UserRole role;
  final String roomId;

  factory RoomParticipant.fromJson(Map<String, dynamic> json) =>
      RoomParticipant(
        id: json['id']?.toString() ?? '',
        fullName:
            json['full_name']?.toString() ??
            json['fullName']?.toString() ??
            'Student User',
        rollNumber:
            json['roll_number']?.toString() ??
            json['rollNumber']?.toString() ??
            '',
        email: json['email']?.toString() ?? '',
        role: UserRole.fromWire(json['role']?.toString()),
        roomId: json['room_id']?.toString() ?? json['roomId']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'fullName': fullName,
    'rollNumber': rollNumber,
    'email': email,
    'role': role.wireValue,
    'roomId': roomId,
  };
}

class RoomMember {
  const RoomMember({
    required this.id,
    required this.fullName,
    required this.rollNumber,
    required this.role,
    required this.roomId,
    this.roomName,
    this.roomCode,
    this.semesterBadge,
    this.batch,
    this.program,
    this.lastSeenAt,
    this.avatarConfig,
  });

  final String id;
  final String fullName;
  final String rollNumber;
  final UserRole role;
  final String roomId;
  final String? roomName;
  final String? roomCode;
  final String? semesterBadge;
  final String? batch;
  final String? program;
  final String? lastSeenAt;
  final AvatarConfig? avatarConfig;

  AvatarConfig get avatar => avatarConfig ?? AvatarConfig.demoForSeed(id);

  RoomMember copyWith({
    String? id,
    String? fullName,
    String? rollNumber,
    UserRole? role,
    String? roomId,
    String? roomName,
    String? roomCode,
    String? semesterBadge,
    String? batch,
    String? program,
    String? lastSeenAt,
    AvatarConfig? avatarConfig,
  }) => RoomMember(
    id: id ?? this.id,
    fullName: fullName ?? this.fullName,
    rollNumber: rollNumber ?? this.rollNumber,
    role: role ?? this.role,
    roomId: roomId ?? this.roomId,
    roomName: roomName ?? this.roomName,
    roomCode: roomCode ?? this.roomCode,
    semesterBadge: semesterBadge ?? this.semesterBadge,
    batch: batch ?? this.batch,
    program: program ?? this.program,
    lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    avatarConfig: avatarConfig ?? this.avatarConfig,
  );

  factory RoomMember.fromJson(Map<String, dynamic> json) {
    final parsedId = json['id']?.toString() ?? '';
    return RoomMember(
      id: parsedId,
      fullName:
          json['full_name']?.toString() ??
          json['fullName']?.toString() ??
          'Student',
      rollNumber:
          json['roll_number']?.toString() ?? json['rollNumber']?.toString() ?? '',
      role: UserRole.fromWire(json['role']?.toString()),
      roomId: json['room_id']?.toString() ?? json['roomId']?.toString() ?? '',
      roomName:
          json['room_name']?.toString() ?? json['roomName']?.toString(),
      roomCode:
          json['room_code']?.toString() ?? json['roomCode']?.toString(),
      semesterBadge:
          json['semester_badge']?.toString() ??
          json['semesterBadge']?.toString(),
      batch: json['batch']?.toString(),
      program: json['program']?.toString(),
      lastSeenAt:
          json['last_seen_at']?.toString() ?? json['lastSeenAt']?.toString(),
      avatarConfig: AvatarConfig.fromJson(
        json['avatar_config'] ?? json['avatarConfig'],
        fallbackSeed: parsedId,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'fullName': fullName,
    'rollNumber': rollNumber,
    'role': role.wireValue,
    'roomId': roomId,
    if (roomName != null) 'roomName': roomName,
    if (roomCode != null) 'roomCode': roomCode,
    if (semesterBadge != null) 'semesterBadge': semesterBadge,
    if (batch != null) 'batch': batch,
    if (program != null) 'program': program,
    if (lastSeenAt != null) 'lastSeenAt': lastSeenAt,
    'avatarConfig': avatar.toJson(),
  };
}

class CourseInfo {
  const CourseInfo({
    this.id,
    this.roomId,
    required this.code,
    required this.subject,
    required this.shortLabel,
    required this.instructor,
  });

  final String? id;
  final String? roomId;
  final String code;
  final String subject;
  final String shortLabel;
  final String instructor;

  factory CourseInfo.fromJson(Map<String, dynamic> json) => CourseInfo(
    id: json['id']?.toString(),
    roomId: json['room_id']?.toString() ?? json['roomId']?.toString(),
    code:
        json['course_code']?.toString() ?? json['code']?.toString() ?? 'GEN',
    subject: json['subject']?.toString() ?? '',
    shortLabel:
        json['short_label']?.toString() ??
        json['shortLabel']?.toString() ??
        json['subject']?.toString() ??
        '',
    instructor: json['instructor']?.toString() ?? 'Faculty',
  );

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    if (roomId != null) 'roomId': roomId,
    'code': code,
    'subject': subject,
    'shortLabel': shortLabel,
    'instructor': instructor,
  };
}

class DeadlineItem {
  const DeadlineItem({
    required this.id,
    this.roomId,
    required this.title,
    required this.subject,
    required this.courseCode,
    required this.type,
    required this.dueAt,
    required this.completed,
    required this.postedBy,
    required this.description,
    required this.submissionMode,
  });

  final String id;
  final String? roomId;
  final String title;
  final String subject;
  final String courseCode;
  final DeadlineType type;
  final int dueAt;
  final bool completed;
  final UploaderRole postedBy;
  final String description;
  final String submissionMode;

  DeadlineItem copyWith({
    String? id,
    String? roomId,
    String? title,
    String? subject,
    String? courseCode,
    DeadlineType? type,
    int? dueAt,
    bool? completed,
    UploaderRole? postedBy,
    String? description,
    String? submissionMode,
  }) {
    return DeadlineItem(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      title: title ?? this.title,
      subject: subject ?? this.subject,
      courseCode: courseCode ?? this.courseCode,
      type: type ?? this.type,
      dueAt: dueAt ?? this.dueAt,
      completed: completed ?? this.completed,
      postedBy: postedBy ?? this.postedBy,
      description: description ?? this.description,
      submissionMode: submissionMode ?? this.submissionMode,
    );
  }

  factory DeadlineItem.fromJson(
    Map<String, dynamic> json, {
    bool? completedOverride,
  }) {
    final rawDue = json['due_at'] ?? json['dueAt'];
    int dueAtMs = 0;
    if (rawDue is int) {
      dueAtMs = rawDue;
    } else if (rawDue is num) {
      dueAtMs = rawDue.toInt();
    } else if (rawDue is String) {
      dueAtMs =
          DateTime.tryParse(rawDue)?.millisecondsSinceEpoch ??
          int.tryParse(rawDue) ??
          0;
    }

    return DeadlineItem(
      id: json['id']?.toString() ?? '',
      roomId: json['room_id']?.toString() ?? json['roomId']?.toString(),
      title: json['title']?.toString() ?? '',
      subject: json['subject']?.toString() ?? 'General',
      courseCode:
          json['course_code']?.toString() ??
          json['courseCode']?.toString() ??
          'GEN',
      type: DeadlineType.fromWire(
        json['task_type']?.toString() ?? json['type']?.toString(),
      ),
      dueAt: dueAtMs,
      completed: completedOverride ?? (json['completed'] == true),
      postedBy: UploaderRole.fromWire(
        json['posted_by']?.toString() ?? json['postedBy']?.toString(),
      ),
      description: json['description']?.toString() ?? '',
      submissionMode:
          json['submission_mode']?.toString() ??
          json['submissionMode']?.toString() ??
          'LMS Portal Upload',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (roomId != null) 'roomId': roomId,
    'title': title,
    'subject': subject,
    'courseCode': courseCode,
    'type': type.wireValue,
    'dueAt': dueAt,
    'completed': completed,
    'postedBy': postedBy.wireValue,
    'description': description,
    'submissionMode': submissionMode,
  };
}

class DocumentPreviewPage {
  const DocumentPreviewPage({
    required this.pageNumber,
    required this.sectionTag,
    required this.heading,
    required this.body,
    required this.bullets,
    this.codeBlock,
  });

  final int pageNumber;
  final String sectionTag;
  final String heading;
  final String body;
  final List<String> bullets;
  final String? codeBlock;

  factory DocumentPreviewPage.fromJson(Map<String, dynamic> json) {
    final rawBullets = json['bullets'];
    return DocumentPreviewPage(
      pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
      sectionTag: json['sectionTag']?.toString() ?? '',
      heading: json['heading']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      bullets: rawBullets is List
          ? rawBullets.map((e) => e.toString()).toList()
          : const [],
      codeBlock: json['codeBlock']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'pageNumber': pageNumber,
    'sectionTag': sectionTag,
    'heading': heading,
    'body': body,
    'bullets': bullets,
    if (codeBlock != null) 'codeBlock': codeBlock,
  };
}

class AssetItem {
  const AssetItem({
    required this.id,
    this.roomId,
    required this.title,
    required this.subject,
    required this.courseCode,
    required this.category,
    required this.fileType,
    required this.uploaderRole,
    required this.uploaderName,
    required this.sizeLabel,
    required this.sizeMb,
    required this.uploadedAt,
    required this.offlineCached,
    required this.pageCount,
    required this.summary,
    this.storagePath,
    this.fileUrl,
    required this.previewPages,
  });

  final String id;
  final String? roomId;
  final String title;
  final String subject;
  final String courseCode;
  final AssetCategory category;
  final AssetFileType fileType;
  final UploaderRole uploaderRole;
  final String uploaderName;
  final String sizeLabel;
  final double sizeMb;
  final String uploadedAt;
  final bool offlineCached;
  final int pageCount;
  final String summary;
  final String? storagePath;
  final String? fileUrl;
  final List<DocumentPreviewPage> previewPages;

  AssetItem copyWith({
    bool? offlineCached,
    String? fileUrl,
    String? storagePath,
  }) => AssetItem(
    id: id,
    roomId: roomId,
    title: title,
    subject: subject,
    courseCode: courseCode,
    category: category,
    fileType: fileType,
    uploaderRole: uploaderRole,
    uploaderName: uploaderName,
    sizeLabel: sizeLabel,
    sizeMb: sizeMb,
    uploadedAt: uploadedAt,
    offlineCached: offlineCached ?? this.offlineCached,
    pageCount: pageCount,
    summary: summary,
    storagePath: storagePath ?? this.storagePath,
    fileUrl: fileUrl ?? this.fileUrl,
    previewPages: previewPages,
  );

  factory AssetItem.fromJson(
    Map<String, dynamic> json, {
    bool? offlineCachedOverride,
  }) {
    final rawPages = json['preview_pages'] ?? json['previewPages'];
    List<DocumentPreviewPage> parsedPages = const [];
    if (rawPages is List) {
      parsedPages = rawPages
          .whereType<Map<String, dynamic>>()
          .map(DocumentPreviewPage.fromJson)
          .toList();
    } else if (rawPages is String && rawPages.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(rawPages) as List<dynamic>;
        parsedPages = decoded
            .whereType<Map<String, dynamic>>()
            .map(DocumentPreviewPage.fromJson)
            .toList();
      } catch (_) {}
    }

    final fileUrl =
        json['file_url']?.toString() ?? json['fileUrl']?.toString();
    final storagePath =
        json['storage_path']?.toString() ?? json['storagePath']?.toString();
    final rawType =
        json['file_type']?.toString() ?? json['fileType']?.toString();
    var fileType = AssetFileType.fromWire(rawType);
    if ((fileType == AssetFileType.pdf || fileType == AssetFileType.docx) &&
        (fileUrl != null || storagePath != null)) {
      final inferred = inferFileTypeFromFile(storagePath ?? fileUrl);
      if (inferred != AssetFileType.file) {
        fileType = inferred;
      }
    }

    final rawCreated =
        json['created_at']?.toString() ?? json['uploadedAt']?.toString() ?? '';

    return AssetItem(
      id: json['id']?.toString() ?? '',
      roomId: json['room_id']?.toString() ?? json['roomId']?.toString(),
      title: json['title']?.toString() ?? '',
      subject: json['subject']?.toString() ?? 'General',
      courseCode:
          json['course_code']?.toString() ??
          json['courseCode']?.toString() ??
          'GEN',
      category: AssetCategory.fromWire(json['category']?.toString()),
      fileType: fileType,
      uploaderRole: UploaderRole.fromWire(
        json['uploader_role']?.toString() ?? json['uploaderRole']?.toString(),
      ),
      uploaderName:
          json['uploader_name']?.toString() ??
          json['uploaderName']?.toString() ??
          'Faculty Desk',
      sizeLabel:
          json['size_label']?.toString() ??
          json['sizeLabel']?.toString() ??
          '1.0 MB',
      sizeMb:
          (json['size_mb'] as num?)?.toDouble() ??
          (json['sizeMb'] as num?)?.toDouble() ??
          1.0,
      uploadedAt: _formatAssetUploadedAt(rawCreated),
      offlineCached:
          offlineCachedOverride ?? (json['offlineCached'] == true),
      pageCount:
          (json['page_count'] as num?)?.toInt() ??
          (json['pageCount'] as num?)?.toInt() ??
          (parsedPages.isNotEmpty ? parsedPages.length : 1),
      summary: json['summary']?.toString() ?? '',
      storagePath: storagePath,
      fileUrl: fileUrl,
      previewPages: parsedPages,
    );
  }

  static String _formatAssetUploadedAt(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw.isNotEmpty ? raw : 'Recently';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0 && now.day == dt.day) {
      final hh = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final mm = dt.minute.toString().padLeft(2, '0');
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      return 'Today, $hh:$mm $ampm';
    }
    if (diff.inDays <= 1 && now.day - dt.day == 1) {
      return 'Yesterday';
    }
    if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    }
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (roomId != null) 'roomId': roomId,
    'title': title,
    'subject': subject,
    'courseCode': courseCode,
    'category': category.wireValue,
    'fileType': fileType.wireValue,
    'uploaderRole': uploaderRole.wireValue,
    'uploaderName': uploaderName,
    'sizeLabel': sizeLabel,
    'sizeMb': sizeMb,
    'uploadedAt': uploadedAt,
    'offlineCached': offlineCached,
    'pageCount': pageCount,
    'summary': summary,
    if (storagePath != null) 'storagePath': storagePath,
    if (fileUrl != null) 'fileUrl': fileUrl,
    'previewPages': previewPages.map((e) => e.toJson()).toList(),
  };
}

class AppPatchUpdate {
  const AppPatchUpdate({
    required this.id,
    required this.versionLabel,
    required this.title,
    required this.message,
    required this.downloadUrl,
    required this.createdAt,
  });

  final String id;
  final String versionLabel;
  final String title;
  final String message;
  final String downloadUrl;
  final String createdAt;

  factory AppPatchUpdate.fromJson(Map<String, dynamic> json) => AppPatchUpdate(
    id: json['id']?.toString() ?? '',
    versionLabel:
        json['version_label']?.toString() ??
        json['versionLabel']?.toString() ??
        '',
    title: json['title']?.toString() ?? '',
    message: json['message']?.toString() ?? '',
    downloadUrl:
        json['download_url']?.toString() ??
        json['downloadUrl']?.toString() ??
        '',
    createdAt:
        json['created_at']?.toString() ?? json['createdAt']?.toString() ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'versionLabel': versionLabel,
    'title': title,
    'message': message,
    'downloadUrl': downloadUrl,
    'createdAt': createdAt,
  };
}

class AdminPopupMessage {
  const AdminPopupMessage({
    required this.id,
    required this.title,
    required this.message,
    required this.severity,
    this.targetRoomId,
    this.targetUserId,
    this.actionLabel,
    this.actionUrl,
    this.imageUrl,
    this.imageStoragePath,
    required this.createdAt,
    this.source = 'popups',
  });

  final String id;
  final String title;
  final String message;
  final AdminPopupSeverity severity;
  final String? targetRoomId;
  final String? targetUserId;
  final String? actionLabel;
  final String? actionUrl;
  final String? imageUrl;
  final String? imageStoragePath;
  final String createdAt;
  final String source;

  factory AdminPopupMessage.fromJson(Map<String, dynamic> json) =>
      AdminPopupMessage(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        severity: AdminPopupSeverity.fromWire(json['severity']?.toString()),
        targetRoomId:
            json['target_room_id']?.toString() ??
            json['targetRoomId']?.toString(),
        targetUserId:
            json['target_user_id']?.toString() ??
            json['targetUserId']?.toString(),
        actionLabel:
            json['action_label']?.toString() ?? json['actionLabel']?.toString(),
        actionUrl:
            json['action_url']?.toString() ?? json['actionUrl']?.toString(),
        imageUrl:
            json['image_url']?.toString() ?? json['imageUrl']?.toString(),
        imageStoragePath:
            json['image_storage_path']?.toString() ??
            json['imageStoragePath']?.toString(),
        createdAt:
            json['created_at']?.toString() ??
            json['createdAt']?.toString() ??
            '',
        source: json['source']?.toString() ?? 'popups',
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'severity': severity.wireValue,
    if (targetRoomId != null) 'targetRoomId': targetRoomId,
    if (targetUserId != null) 'targetUserId': targetUserId,
    if (actionLabel != null) 'actionLabel': actionLabel,
    if (actionUrl != null) 'actionUrl': actionUrl,
    if (imageUrl != null) 'imageUrl': imageUrl,
    if (imageStoragePath != null) 'imageStoragePath': imageStoragePath,
    'createdAt': createdAt,
    'source': source,
  };
}

class RoomMessage {
  const RoomMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String roomId;
  final String senderId;
  final String senderName;
  final UserRole senderRole;
  final String body;
  final String createdAt;

  factory RoomMessage.fromJson(Map<String, dynamic> json) => RoomMessage(
    id: json['id']?.toString() ?? '',
    roomId: json['room_id']?.toString() ?? json['roomId']?.toString() ?? '',
    senderId:
        json['sender_id']?.toString() ?? json['senderId']?.toString() ?? '',
    senderName:
        json['sender_name']?.toString() ??
        json['senderName']?.toString() ??
        'Member',
    senderRole: UserRole.fromWire(
      json['sender_role']?.toString() ?? json['senderRole']?.toString(),
    ),
    body: json['body']?.toString() ?? '',
    createdAt:
        json['created_at']?.toString() ?? json['createdAt']?.toString() ?? '',
  );
}

class UserProfileRecord {
  const UserProfileRecord({
    required this.id,
    required this.fullName,
    required this.rollNumber,
    required this.program,
    required this.semesterBadge,
    required this.batch,
    required this.email,
    required this.role,
    this.roomId,
    this.roomName,
    this.roomCode,
    required this.cgpa,
    required this.courseAlerts,
    required this.reminderPrefs,
    this.avatarConfig,
  });

  final String id;
  final String fullName;
  final String rollNumber;
  final String program;
  final String semesterBadge;
  final String batch;
  final String email;
  final UserRole role;
  final String? roomId;
  final String? roomName;
  final String? roomCode;
  final String cgpa;
  final Map<String, bool> courseAlerts;
  final ReminderPrefs reminderPrefs;
  final AvatarConfig? avatarConfig;

  AvatarConfig get avatar => avatarConfig ?? AvatarConfig.demoForSeed(id);

  static const UserProfileRecord defaults = UserProfileRecord(
    id: 'default-profile',
    fullName: 'Aarav Sharma',
    rollNumber: '23CSE1042',
    program: 'B.Tech Computer Science & Engg.',
    semesterBadge: 'SEMESTER III • B.TECH CSE',
    batch: 'Batch B2 • Section A',
    email: 'aarav.23cse1042@univ.edu',
    role: UserRole.student,
    cgpa: '9.14',
    courseAlerts: {},
    reminderPrefs: ReminderPrefs.defaults,
  );

  UserProfileRecord copyWith({
    String? id,
    String? fullName,
    String? rollNumber,
    String? program,
    String? semesterBadge,
    String? batch,
    String? email,
    UserRole? role,
    String? roomId,
    String? roomName,
    String? roomCode,
    String? cgpa,
    Map<String, bool>? courseAlerts,
    ReminderPrefs? reminderPrefs,
    AvatarConfig? avatarConfig,
  }) => UserProfileRecord(
    id: id ?? this.id,
    fullName: fullName ?? this.fullName,
    rollNumber: rollNumber ?? this.rollNumber,
    program: program ?? this.program,
    semesterBadge: semesterBadge ?? this.semesterBadge,
    batch: batch ?? this.batch,
    email: email ?? this.email,
    role: role ?? this.role,
    roomId: roomId ?? this.roomId,
    roomName: roomName ?? this.roomName,
    roomCode: roomCode ?? this.roomCode,
    cgpa: cgpa ?? this.cgpa,
    courseAlerts: courseAlerts ?? this.courseAlerts,
    reminderPrefs: reminderPrefs ?? this.reminderPrefs,
    avatarConfig: avatarConfig ?? this.avatarConfig,
  );

  factory UserProfileRecord.fromJson(Map<String, dynamic> json) {
    final rawAlerts = json['course_alerts'] ?? json['courseAlerts'];
    final alerts = <String, bool>{};
    if (rawAlerts is Map) {
      for (final entry in rawAlerts.entries) {
        alerts[entry.key.toString()] = entry.value == true;
      }
    }
    final rawPrefs = json['reminder_prefs'] ?? json['reminderPrefs'];
    final prefsMap = rawPrefs is Map<String, dynamic>
        ? rawPrefs
        : (rawPrefs is Map
              ? Map<String, dynamic>.from(rawPrefs)
              : <String, dynamic>{});
    final parsedId = json['id']?.toString() ?? 'default-profile';

    return UserProfileRecord(
      id: parsedId,
      fullName:
          json['full_name']?.toString() ??
          json['fullName']?.toString() ??
          'Student User',
      rollNumber:
          json['roll_number']?.toString() ??
          json['rollNumber']?.toString() ??
          '23CSE0000',
      program:
          json['program']?.toString() ?? 'B.Tech Computer Science & Engg.',
      semesterBadge:
          json['semester_badge']?.toString() ??
          json['semesterBadge']?.toString() ??
          'SEMESTER III • B.TECH CSE',
      batch: json['batch']?.toString() ?? 'Batch B2 • Section A',
      email: json['email']?.toString() ?? '',
      role: UserRole.fromWire(json['role']?.toString()),
      roomId: json['room_id']?.toString() ?? json['roomId']?.toString(),
      roomName:
          json['room_name']?.toString() ?? json['roomName']?.toString(),
      roomCode:
          json['room_code']?.toString() ?? json['roomCode']?.toString(),
      cgpa: json['cgpa']?.toString() ?? '9.00',
      courseAlerts: alerts,
      reminderPrefs: ReminderPrefs.fromJson(prefsMap),
      avatarConfig: AvatarConfig.fromJson(
        json['avatar_config'] ?? json['avatarConfig'],
        fallbackSeed: parsedId,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'fullName': fullName,
    'rollNumber': rollNumber,
    'program': program,
    'semesterBadge': semesterBadge,
    'batch': batch,
    'email': email,
    'role': role.wireValue,
    if (roomId != null) 'roomId': roomId,
    if (roomName != null) 'roomName': roomName,
    if (roomCode != null) 'roomCode': roomCode,
    'cgpa': cgpa,
    'courseAlerts': courseAlerts,
    'reminderPrefs': reminderPrefs.toJson(),
    'avatarConfig': avatar.toJson(),
  };
}

class PickedFilePayload {
  const PickedFilePayload({
    required this.name,
    this.uri,
    this.mimeType,
    this.size,
    this.bytes,
  });

  final String name;
  final String? uri;
  final String? mimeType;
  final int? size;
  final List<int>? bytes;
}

class NewDeadlineInput {
  const NewDeadlineInput({
    required this.title,
    required this.subject,
    required this.type,
    this.dueAt,
    this.hoursFromNow,
    required this.description,
    required this.submissionMode,
    this.roomId,
  });

  final String title;
  final String subject;
  final DeadlineType type;
  final int? dueAt;
  final double? hoursFromNow;
  final String description;
  final String submissionMode;
  final String? roomId;
}

class NewAssetInput {
  const NewAssetInput({
    required this.title,
    required this.subject,
    required this.category,
    required this.fileType,
    required this.sizeLabel,
    required this.summary,
    this.pickedFile,
    this.roomId,
  });

  final String title;
  final String subject;
  final AssetCategory category;
  final AssetFileType fileType;
  final String sizeLabel;
  final String summary;
  final PickedFilePayload? pickedFile;
  final String? roomId;
}
