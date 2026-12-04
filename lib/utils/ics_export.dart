import '../../domain/models/academic_models.dart';
import 'ics_export_stub.dart'
    if (dart.library.io) 'ics_export_mobile.dart'
    if (dart.library.js_interop) 'ics_export_web.dart'
    as platform_ics;

String _escapeIcsText(String value) {
  return value
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll('\r\n', '\\n')
      .replaceAll('\n', '\\n');
}

String _formatIcsUtc(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  final ss = d.second.toString().padLeft(2, '0');
  return '$y$m${day}T$hh$mm${ss}Z';
}

String buildDeadlinesIcs(
  List<DeadlineItem> deadlines, {
  String calendarName = 'Samay Deadlines',
}) {
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final active = deadlines
      .where((d) => !d.completed && d.dueAt > nowMs)
      .toList()
    ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Samay//Academic Deadlines//EN',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'X-WR-CALNAME:${_escapeIcsText(calendarName)}',
  ];

  final stamp = _formatIcsUtc(nowMs);
  for (final d in active) {
    final startMs = (d.dueAt - 3600000) > nowMs ? d.dueAt - 3600000 : nowMs;
    final endMs = (startMs + 900000) > d.dueAt ? startMs + 900000 : d.dueAt;
    final desc = [
      '${d.courseCode} • ${d.subject} (${d.type.wireValue})',
      if (d.submissionMode.isNotEmpty) 'Submit via: ${d.submissionMode}',
      if (d.description.isNotEmpty) d.description,
    ].join('\n');

    lines.addAll([
      'BEGIN:VEVENT',
      'UID:samay-${d.id}@samay.app',
      'DTSTAMP:$stamp',
      'DTSTART:${_formatIcsUtc(startMs)}',
      'DTEND:${_formatIcsUtc(endMs)}',
      'SUMMARY:${_escapeIcsText('${d.courseCode}: ${d.title}')}',
      'DESCRIPTION:${_escapeIcsText(desc)}',
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      'DESCRIPTION:Deadline in 2 hours',
      'TRIGGER:-PT2H',
      'END:VALARM',
      'END:VEVENT',
    ]);
  }

  lines.add('END:VCALENDAR');
  return '${lines.join('\r\n')}\r\n';
}

Future<bool> exportDeadlinesToCalendar(
  List<DeadlineItem> deadlines, [
  String? roomName,
]) async {
  final calName = (roomName != null && roomName.trim().isNotEmpty)
      ? 'Samay • ${roomName.trim()}'
      : 'Samay Deadlines';
  final ics = buildDeadlinesIcs(deadlines, calendarName: calName);
  return platform_ics.exportIcsContent('samay-deadlines.ics', ics);
}
