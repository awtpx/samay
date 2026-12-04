import 'package:intl/intl.dart';

enum DeadlineUrgency { completed, urgent, dueSoon, normal }

String formatCountdown(int dueAtMs, int nowMs) {
  final diff = dueAtMs - nowMs;
  if (diff <= 0) {
    final overdueMins = (-diff / 60000).floor();
    if (overdueMins < 60) return '${overdueMins}m overdue';
    final overdueHours = (overdueMins / 60).floor();
    if (overdueHours < 24) return '${overdueHours}h overdue';
    return '${(overdueHours / 24).floor()}d overdue';
  }

  final totalSeconds = (diff / 1000).floor();
  final days = totalSeconds ~/ 86400;
  final hours = (totalSeconds % 86400) ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;

  if (days > 0) {
    return '${days}d ${hours.toString().padLeft(2, '0')}h left';
  }
  if (hours > 0) {
    return '${hours}h ${minutes.toString().padLeft(2, '0')}m left';
  }
  return '${minutes.toString().padLeft(2, '0')}m ${seconds.toString().padLeft(2, '0')}s left';
}

String formatDueTimestamp(int dueAtMs, [int? nowMs]) {
  final dueDate = DateTime.fromMillisecondsSinceEpoch(dueAtMs);
  final nowDate = DateTime.fromMillisecondsSinceEpoch(
    nowMs ?? DateTime.now().millisecondsSinceEpoch,
  );
  final todayStart = DateTime(nowDate.year, nowDate.month, nowDate.day);
  final dueStart = DateTime(dueDate.year, dueDate.month, dueDate.day);
  final diffDays = dueStart.difference(todayStart).inDays;

  final timeStr = DateFormat('h:mm a').format(dueDate);
  if (diffDays == 0) return 'Today, $timeStr';
  if (diffDays == 1) return 'Tomorrow, $timeStr';

  final dateStr = DateFormat('EEE, d MMM').format(dueDate);
  return '$dateStr • $timeStr';
}

DeadlineUrgency getDeadlineUrgency(int dueAtMs, bool completed, int nowMs) {
  if (completed) return DeadlineUrgency.completed;
  final hoursLeft = (dueAtMs - nowMs) / 3600000.0;
  if (hoursLeft < 24) return DeadlineUrgency.urgent;
  if (hoursLeft <= 72) return DeadlineUrgency.dueSoon;
  return DeadlineUrgency.normal;
}

bool isDueToday(int dueAtMs, int nowMs) {
  return (dueAtMs - nowMs) / 3600000.0 <= 24.0;
}

String formatRemainingDetailed(int dueAtMs, [int? nowMs]) {
  final diff = dueAtMs - (nowMs ?? DateTime.now().millisecondsSinceEpoch);
  if (diff <= 0) return 'Selected time has already passed';
  final totalMinutes = (diff / 60000).ceil();
  final days = totalMinutes ~/ (60 * 24);
  final hours = (totalMinutes % (60 * 24)) ~/ 60;
  final mins = totalMinutes % 60;

  final parts = <String>[];
  if (days > 0) parts.add('${days}d');
  if (hours > 0 || days > 0) parts.add('${hours}h');
  parts.add('${mins}m');
  return '${parts.join(' ')} remaining';
}

String formatHHMM12h(String hhmm) {
  final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(hhmm.trim());
  if (match == null) return hhmm;
  final h = int.tryParse(match.group(1)!) ?? 0;
  final m = int.tryParse(match.group(2)!) ?? 0;
  final period = h >= 12 ? 'PM' : 'AM';
  final hour12 = h % 12 == 0 ? 12 : h % 12;
  return '$hour12:${m.toString().padLeft(2, '0')} $period';
}

String formatRelativeTime(int timestampMs, [int? nowMs]) {
  if (timestampMs <= 0) return '';
  final diffMs = (nowMs ?? DateTime.now().millisecondsSinceEpoch) - timestampMs;
  if (diffMs < 60000) return 'just now';
  final mins = diffMs ~/ 60000;
  if (mins < 60) return '${mins}m ago';
  final hrs = mins ~/ 60;
  if (hrs < 24) return '${hrs}h ago';
  return '${hrs ~/ 24}d ago';
}
