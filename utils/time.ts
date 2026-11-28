export type DeadlineUrgency = 'completed' | 'urgent' | 'dueSoon' | 'normal';

export function formatCountdown(dueAt: number, now: number): string {
  const diff = dueAt - now;
  if (diff <= 0) {
    const absMins = Math.floor(Math.abs(diff) / 60000);
    if (absMins < 60) return `${Math.max(1, absMins)}m overdue`;
    const absHours = Math.floor(absMins / 60);
    if (absHours < 24) return `${absHours}h overdue`;
    return `${Math.floor(absHours / 24)}d overdue`;
  }

  const totalSeconds = Math.floor(diff / 1000);
  const days = Math.floor(totalSeconds / 86400);
  const hours = Math.floor((totalSeconds % 86400) / 3600);
  const minutes = Math.floor((totalSeconds % 3600) / 60);
  const seconds = totalSeconds % 60;

  if (days >= 1) {
    return `${days}d ${hours}h left`;
  }
  if (hours >= 1) {
    return `${hours}h ${minutes}m left`;
  }
  return `${minutes}m ${seconds}s left`;
}

export function formatDueTimestamp(dueAt: number, now: number): string {
  const date = new Date(dueAt);
  const today = new Date(now);
  const tomorrow = new Date(now + 86400000);

  const timeStr = date.toLocaleTimeString([], {
    hour: 'numeric',
    minute: '2-digit',
  });

  const isSameDay = (a: Date, b: Date) =>
    a.getFullYear() === b.getFullYear() &&
    a.getMonth() === b.getMonth() &&
    a.getDate() === b.getDate();

  if (isSameDay(date, today)) {
    return `Today, ${timeStr}`;
  }
  if (isSameDay(date, tomorrow)) {
    return `Tomorrow, ${timeStr}`;
  }
  const dateStr = date.toLocaleDateString([], {
    weekday: 'short',
    day: 'numeric',
    month: 'short',
  });
  return `${dateStr} • ${timeStr}`;
}

export function getDeadlineUrgency(
  dueAt: number,
  completed: boolean,
  now: number
): DeadlineUrgency {
  if (completed) return 'completed';
  const diffHours = (dueAt - now) / (1000 * 60 * 60);
  if (diffHours < 24) return 'urgent';
  if (diffHours <= 72) return 'dueSoon';
  return 'normal';
}

export function isDueToday(dueAt: number, now: number): boolean {
  const diffHours = (dueAt - now) / (1000 * 60 * 60);
  return diffHours <= 24;
}

export function filterActiveDeadlines<T extends { dueAt: number }>(
  items: T[],
  now = Date.now()
): T[] {
  return items.filter((item) => item.dueAt > now);
}

export function formatRemainingDetailed(
  dueAt: number,
  now = Date.now()
): string {
  const diff = dueAt - now;
  if (diff <= 0) return 'Selected time has already passed';
  const totalMinutes = Math.max(1, Math.round(diff / 60000));
  const days = Math.floor(totalMinutes / (60 * 24));
  const hours = Math.floor((totalMinutes % (60 * 24)) / 60);
  const minutes = totalMinutes % 60;

  const parts: string[] = [];
  if (days > 0) parts.push(`${days}d`);
  if (hours > 0) parts.push(`${hours}h`);
  if (minutes > 0 || parts.length === 0) parts.push(`${minutes}m`);
  return `${parts.join(' ')} remaining`;
}
