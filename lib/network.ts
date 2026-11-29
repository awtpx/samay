import { Platform } from 'react-native';
import {
  CourseInfo,
  SUBJECT_TO_CODE,
} from '@/constants/mockData';

export type NotificationSoundId =
  | 'samay_chime'
  | 'samay_bell'
  | 'samay_pulse'
  | 'samay_soft'
  | 'custom'
  | 'default'
  | 'silent';

export interface NotificationSoundOption {
  id: NotificationSoundId;
  label: string;
  rawName?: string;
}

export const NOTIFICATION_SOUND_OPTIONS: NotificationSoundOption[] = [
  { id: 'samay_chime', label: 'Samay Chime', rawName: 'samay_chime' },
  { id: 'samay_bell', label: 'Campus Bell', rawName: 'samay_bell' },
  { id: 'samay_pulse', label: 'Quick Pulse', rawName: 'samay_pulse' },
  { id: 'samay_soft', label: 'Soft Pluck', rawName: 'samay_soft' },
  { id: 'default', label: 'System Default' },
  { id: 'silent', label: 'Silent' },
];

export interface ReminderPrefs {
  before24h: boolean;
  before2h: boolean;
  instantAssetAlerts: boolean;
  quietHoursEnabled?: boolean;
  quietHoursStart?: string;
  quietHoursEnd?: string;
  notificationSound?: NotificationSoundId;
  customSoundUri?: string;
  customSoundName?: string;
}

export const DEFAULT_REMINDER_PREFS: Required<ReminderPrefs> = {
  before24h: true,
  before2h: true,
  instantAssetAlerts: true,
  quietHoursEnabled: false,
  quietHoursStart: '23:00',
  quietHoursEnd: '07:00',
  notificationSound: 'samay_chime',
  customSoundUri: '',
  customSoundName: '',
};

const VALID_SOUNDS = new Set<NotificationSoundId>([
  'samay_chime',
  'samay_bell',
  'samay_pulse',
  'samay_soft',
  'custom',
  'default',
  'silent',
]);

export function normalizeReminderPrefs(
  raw?: Partial<ReminderPrefs> | null
): Required<ReminderPrefs> {
  const customSoundUri =
    typeof raw?.customSoundUri === 'string' ? raw.customSoundUri.trim() : '';
  const customSoundName =
    typeof raw?.customSoundName === 'string' ? raw.customSoundName.trim() : '';
  const rawSound = typeof raw?.notificationSound === 'string' ? raw.notificationSound : '';
  const migratedSound: string = rawSound.endsWith('_chime')
    ? 'samay_chime'
    : rawSound.endsWith('_bell')
      ? 'samay_bell'
      : rawSound.endsWith('_pulse')
        ? 'samay_pulse'
        : rawSound.endsWith('_soft')
          ? 'samay_soft'
          : rawSound;
  let sound =
    migratedSound && VALID_SOUNDS.has(migratedSound as NotificationSoundId)
      ? (migratedSound as NotificationSoundId)
      : DEFAULT_REMINDER_PREFS.notificationSound;
  if (sound === 'custom' && !customSoundUri) {
    sound = DEFAULT_REMINDER_PREFS.notificationSound;
  }
  return {
    before24h: raw?.before24h ?? DEFAULT_REMINDER_PREFS.before24h,
    before2h: raw?.before2h ?? DEFAULT_REMINDER_PREFS.before2h,
    instantAssetAlerts:
      raw?.instantAssetAlerts ?? DEFAULT_REMINDER_PREFS.instantAssetAlerts,
    quietHoursEnabled:
      raw?.quietHoursEnabled ?? DEFAULT_REMINDER_PREFS.quietHoursEnabled,
    quietHoursStart:
      raw?.quietHoursStart?.trim() || DEFAULT_REMINDER_PREFS.quietHoursStart,
    quietHoursEnd:
      raw?.quietHoursEnd?.trim() || DEFAULT_REMINDER_PREFS.quietHoursEnd,
    notificationSound: sound,
    customSoundUri,
    customSoundName,
  };
}

export interface PickedFilePayload {
  uri: string;
  name: string;
  mimeType?: string;
  size?: number;
  webFile?: Blob;
}

export function isDeviceOnline(): boolean {
  if (
    Platform.OS === 'web' &&
    typeof navigator !== 'undefined' &&
    typeof navigator.onLine === 'boolean'
  ) {
    return navigator.onLine;
  }
  return true;
}

export function isNetworkError(err: unknown): boolean {
  if (!isDeviceOnline()) return true;
  const record =
    err && typeof err === 'object'
      ? (err as { message?: unknown; name?: unknown })
      : null;
  const name = typeof record?.name === 'string' ? record.name.toLowerCase() : '';
  const msg = String(record?.message ?? err ?? '').toLowerCase();
  if (name === 'aborterror') return true;
  return (
    msg.includes('aborted') ||
    msg.includes('abort') ||
    msg.includes('failed to fetch') ||
    msg.includes('fetch failed') ||
    msg.includes('network request failed') ||
    msg.includes('networkerror') ||
    msg.includes('network changed') ||
    msg.includes('err_network_changed') ||
    msg.includes('load failed') ||
    msg.includes('fetcherror') ||
    msg.includes('err_internet_disconnected') ||
    msg.includes('unknownhostexception') ||
    msg.includes('unable to resolve host') ||
    msg.includes('no address associated with hostname') ||
    msg.includes('connectexception') ||
    msg.includes('socketexception') ||
    msg.includes('sockettimeoutexception') ||
    msg.includes('sslhandshakeexception') ||
    msg.includes('eofexception') ||
    msg.includes('broken pipe') ||
    msg.includes('software caused connection abort') ||
    msg.includes('stream was reset') ||
    msg.includes('econnrefused') ||
    msg.includes('econnreset') ||
    msg.includes('enotfound') ||
    msg.includes('enetunreach') ||
    msg.includes('network is unreachable') ||
    msg.includes('connection reset') ||
    msg.includes('timed out') ||
    msg.includes('timeout')
  );
}

export function isAuthNetworkFailure(err: unknown): boolean {
  if (isNetworkError(err)) return true;
  if (!err || typeof err !== 'object') return false;
  const record = err as { name?: unknown; status?: unknown; code?: unknown };
  if (record.name === 'AuthRetryableFetchError') return true;
  if (record.status === 0) return true;
  return false;
}

export function isCredentialRejectedError(err: unknown): boolean {
  if (!err || typeof err !== 'object' || isAuthNetworkFailure(err)) {
    return false;
  }
  const record = err as { message?: unknown; code?: unknown };
  const code = typeof record.code === 'string' ? record.code.toLowerCase() : '';
  const msg =
    typeof record.message === 'string' ? record.message.toLowerCase() : '';
  return (
    code === 'invalid_credentials' ||
    code === 'user_not_found' ||
    code === 'user_banned' ||
    msg.includes('invalid login credentials') ||
    msg.includes('invalid credentials') ||
    msg.includes('user not found') ||
    msg.includes('user is banned')
  );
}

export async function probeSupabaseReachable(
  supabaseUrl: string,
  publishableKey: string,
  timeoutMs = 3500
): Promise<boolean> {
  if (!isDeviceOnline()) return false;
  if (!supabaseUrl || !publishableKey || typeof fetch !== 'function') {
    return false;
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(`${supabaseUrl}/auth/v1/health`, {
      method: 'GET',
      headers: { apikey: publishableKey },
      signal: controller.signal,
    });
    return res.status > 0;
  } catch {
    return false;
  } finally {
    clearTimeout(timer);
  }
}

export function isSchemaMissingError(err: unknown): boolean {
  if (!err || typeof err !== 'object') return false;
  const record = err as { code?: unknown; message?: unknown };
  const code = typeof record.code === 'string' ? record.code : '';
  const msg = typeof record.message === 'string' ? record.message : '';
  return (
    code === 'PGRST202' ||
    code === 'PGRST205' ||
    code === 'PGRST204' ||
    code === '42883' ||
    code === '42P01' ||
    code === '42703' ||
    msg.includes('schema cache') ||
    msg.includes('Could not find the table') ||
    msg.includes('Could not find the function') ||
    msg.includes('Could not find the') ||
    (msg.includes('column') && msg.includes('does not exist'))
  );
}

function sanitizeUserErrorMessage(
  rawMessage: string,
  fallbackMessage: string
): string {
  let clean = rawMessage
    .replace(/^(error|typeerror|authapierror):\s*/i, '')
    .replace(/java\.[a-z0-9_.]+:\s*/gi, '')
    .replace(/https?:\/\/[^\s"']+/gi, '')
    .replace(/[a-z0-9-]+\.supabase\.co[^\s"']*/gi, '')
    .replace(/\bsupabase\b/gi, 'server')
    .replace(/\s+/g, ' ')
    .trim();

  if (
    !clean ||
    clean.length > 120 ||
    /no address associated with hostname|unable to resolve host/i.test(clean)
  ) {
    return fallbackMessage;
  }
  return clean;
}

export function extractErrorInfo(
  errOrMsg: unknown,
  fallbackMessage: string
): { message: string; code?: string } {
  if (isNetworkError(errOrMsg)) {
    return {
      message: 'No internet connection. Please check your network and try again.',
    };
  }
  if (typeof errOrMsg === 'string') {
    return {
      message: sanitizeUserErrorMessage(errOrMsg, fallbackMessage),
    };
  }
  if (errOrMsg && typeof errOrMsg === 'object') {
    const record = errOrMsg as { message?: unknown; code?: unknown };
    const rawMsg =
      typeof record.message === 'string' && record.message.trim()
        ? record.message.trim()
        : fallbackMessage;
    return {
      message: sanitizeUserErrorMessage(rawMsg, fallbackMessage),
    };
  }
  return { message: fallbackMessage };
}

export function resolveCourseCodeFallback(
  subjectName: string,
  subjects: CourseInfo[]
): string {
  if (subjectName.trim().toLowerCase() === 'general') return 'GEN';
  const matched = subjects.find((s) => s.subject === subjectName);
  return matched?.code || SUBJECT_TO_CODE[subjectName] || 'SUBJ';
}
