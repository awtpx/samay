import * as FileSystem from 'expo-file-system/legacy';
import { NativeModules, Platform, Share } from 'react-native';
import { DeadlineItem } from '@/constants/mockData';

function formatIcsDateUtc(timestampMs: number): string {
  const d = new Date(timestampMs);
  const pad = (n: number) => String(n).padStart(2, '0');
  return (
    `${d.getUTCFullYear()}` +
    `${pad(d.getUTCMonth() + 1)}` +
    `${pad(d.getUTCDate())}T` +
    `${pad(d.getUTCHours())}` +
    `${pad(d.getUTCMinutes())}` +
    `${pad(d.getUTCSeconds())}Z`
  );
}

function escapeIcsText(value: string): string {
  return value
    .replace(/\\/g, '\\\\')
    .replace(/\r?\n/g, '\\n')
    .replace(/;/g, '\\;')
    .replace(/,/g, '\\,');
}

export function buildDeadlinesIcs(
  deadlines: DeadlineItem[],
  calendarName = 'Vuhoo Deadlines'
): string {
  const now = Date.now();
  const stamp = formatIcsDateUtc(now);
  const upcoming = [...deadlines]
    .filter((d) => !d.completed && d.dueAt > now)
    .sort((a, b) => a.dueAt - b.dueAt);

  const lines: string[] = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Vuhoo//Academic Deadlines//EN',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    `X-WR-CALNAME:${escapeIcsText(calendarName)}`,
  ];

  for (const item of upcoming) {
    const startMs = Math.max(now, item.dueAt - 60 * 60 * 1000);
    const endMs = Math.max(startMs + 15 * 60 * 1000, item.dueAt);
    const summary = `[${item.courseCode}] ${item.title}`;
    const descParts = [
      `${item.subject} (${item.type})`,
      item.submissionMode ? `Submission: ${item.submissionMode}` : '',
      item.description ? item.description : '',
    ].filter(Boolean);

    lines.push(
      'BEGIN:VEVENT',
      `UID:vuhoo-${item.id}@academichub.app`,
      `DTSTAMP:${stamp}`,
      `DTSTART:${formatIcsDateUtc(startMs)}`,
      `DTEND:${formatIcsDateUtc(endMs)}`,
      `SUMMARY:${escapeIcsText(summary)}`,
      `DESCRIPTION:${escapeIcsText(descParts.join('\n'))}`,
      `LOCATION:${escapeIcsText(item.submissionMode || 'Vuhoo')}`,
      'STATUS:CONFIRMED',
      'BEGIN:VALARM',
      'TRIGGER:-PT2H',
      'ACTION:DISPLAY',
      `DESCRIPTION:${escapeIcsText(`${summary} due in 2 hours`)}`,
      'END:VALARM',
      'END:VEVENT'
    );
  }

  lines.push('END:VCALENDAR');
  return `${lines.join('\r\n')}\r\n`;
}

interface NativeCalendarShareBridge {
  shareCalendarIcs?: (fileName: string, content: string) => Promise<boolean>;
}

export async function exportDeadlinesToCalendar(
  deadlines: DeadlineItem[],
  roomName?: string
): Promise<{ exportedCount: number; error?: string }> {
  const now = Date.now();
  const upcoming = deadlines.filter((d) => !d.completed && d.dueAt > now);
  if (upcoming.length === 0) {
    return {
      exportedCount: 0,
      error: 'No upcoming incomplete deadlines to export.',
    };
  }

  const calTitle = roomName ? `Vuhoo • ${roomName}` : 'Vuhoo Deadlines';
  const icsContent = buildDeadlinesIcs(upcoming, calTitle);
  const fileName = 'vuhoo-deadlines.ics';

  if (Platform.OS === 'web') {
    if (typeof document === 'undefined') {
      return { exportedCount: 0, error: 'Calendar download unavailable.' };
    }
    const blob = new Blob([icsContent], {
      type: 'text/calendar;charset=utf-8',
    });
    const url = URL.createObjectURL(blob);
    const anchor = document.createElement('a');
    anchor.href = url;
    anchor.download = fileName;
    document.body.appendChild(anchor);
    anchor.click();
    document.body.removeChild(anchor);
    setTimeout(() => URL.revokeObjectURL(url), 1000);
    return { exportedCount: upcoming.length };
  }

  if (Platform.OS === 'android') {
    const nativeMod = NativeModules?.ApkUpdater as
      | NativeCalendarShareBridge
      | undefined;
    if (nativeMod?.shareCalendarIcs) {
      try {
        await nativeMod.shareCalendarIcs(fileName, icsContent);
        return { exportedCount: upcoming.length };
      } catch (err) {
        return {
          exportedCount: 0,
          error:
            err instanceof Error && err.message
              ? err.message
              : 'Could not open calendar app for .ics export.',
        };
      }
    }
  }

  try {
    const baseDir = FileSystem.cacheDirectory ?? FileSystem.documentDirectory;
    if (!baseDir) {
      return {
        exportedCount: 0,
        error: 'Local storage directory is unavailable for .ics export.',
      };
    }
    const fileUri = `${baseDir}${fileName}`;
    await FileSystem.writeAsStringAsync(fileUri, icsContent, {
      encoding: FileSystem.EncodingType.UTF8,
    });
    await Share.share({
      title: calTitle,
      url: fileUri,
      message:
        Platform.OS === 'ios'
          ? undefined
          : `Exported ${upcoming.length} upcoming deadlines from Vuhoo.`,
    });
    return { exportedCount: upcoming.length };
  } catch (err) {
    return {
      exportedCount: 0,
      error:
        err instanceof Error && err.message
          ? err.message
          : 'Failed to export .ics calendar file.',
    };
  }
}
