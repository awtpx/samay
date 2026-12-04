import '../domain/models/academic_models.dart';

const List<String> assetCategories = [
  'All',
  'Lecture Notes',
  'Lab Manuals',
  'PYQs',
  'Assignments',
];

const List<CourseInfo> defaultCourses = [
  CourseInfo(
    id: 'sub-cs301',
    roomId: 'room-cse-sem3',
    code: 'CS301',
    subject: 'Cybersecurity',
    shortLabel: 'Cybersec',
    instructor: 'Dr. R. Subramanian',
  ),
  CourseInfo(
    id: 'sub-cs304',
    roomId: 'room-cse-sem3',
    code: 'CS304',
    subject: 'Cloud Computing',
    shortLabel: 'Cloud',
    instructor: 'Prof. N. Kulkarni',
  ),
  CourseInfo(
    id: 'sub-cs302',
    roomId: 'room-cse-sem3',
    code: 'CS302',
    subject: 'Computer Networks',
    shortLabel: 'Networks',
    instructor: 'Dr. A. Deshmukh',
  ),
  CourseInfo(
    id: 'sub-ma301',
    roomId: 'room-cse-sem3',
    code: 'MA301',
    subject: 'Mathematics',
    shortLabel: 'Math III',
    instructor: 'Prof. S. Iyer',
  ),
];

const Map<String, String> subjectToCode = {
  'General': 'GEN',
  'Cybersecurity': 'CS301',
  'Cloud Computing': 'CS304',
  'Computer Networks': 'CS302',
  'Mathematics': 'MA301',
};

String resolveCourseCodeFallback(String subject, List<CourseInfo> subjects) {
  final trimmed = subject.trim();
  if (trimmed.isEmpty) return 'GEN';
  for (final s in subjects) {
    if (s.subject.toLowerCase() == trimmed.toLowerCase()) {
      return s.code;
    }
  }
  return subjectToCode[trimmed] ??
      trimmed
          .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
          .toUpperCase()
          .padRight(3, 'X')
          .substring(0, 5.clamp(0, trimmed.length));
}

List<DocumentPreviewPage> buildDefaultPreviewPages({
  required String title,
  required String subject,
  required String courseCode,
  required String summary,
  String? fileName,
}) {
  return [
    DocumentPreviewPage(
      pageNumber: 1,
      sectionTag: '$courseCode • ${subject.toUpperCase()}',
      heading: title,
      body: summary.isNotEmpty
          ? summary
          : 'Uploaded academic resource for $subject ($courseCode).',
      bullets: [
        if (fileName != null && fileName.isNotEmpty) 'File: $fileName',
        'Use Open File / Open Offline below to view the full document.',
      ],
    ),
  ];
}
