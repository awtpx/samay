import AsyncStorage from '@react-native-async-storage/async-storage';
import * as BackgroundTask from 'expo-background-task';
import Constants from 'expo-constants';
import * as Notifications from 'expo-notifications';
import { Linking, NativeModules, Platform } from 'react-native';
import {
  AdminPopupMessage,
  AppPatchUpdate,
  AssetItem,
  DeadlineItem,
} from '@/constants/mockData';
import { getInstalledAppVersion, isPopupVersionLabel } from '@/lib/appVersion';
import { formatAdminPopupAlertContent } from '@/lib/notificationRouting';
import {
  DEFAULT_REMINDER_PREFS,
  normalizeReminderPrefs,
  NotificationSoundId,
  ReminderPrefs,
} from '@/lib/network';

export const DEADLINE_CHANNEL_ID = 'deadline-alerts';

function hashCustomSoundUri(uri: string): string {
  let hash = 0;
  for (let i = 0; i < uri.length; i++) {
    hash = (hash * 31 + uri.charCodeAt(i)) >>> 0;
  }
  return hash.toString(36).slice(0, 8) || 'file';
}

function resolveSoundChannelConfig(
  soundId?: NotificationSoundId,
  customSoundUri?: string
): {
  soundId: NotificationSoundId;
  channelId: string;
  channelName: string;
  androidSound: string | null;
  iosSound: string | boolean;
  customUri?: string;
} {
  const resolved = soundId || DEFAULT_REMINDER_PREFS.notificationSound;
  if (resolved === 'custom' && customSoundUri?.trim()) {
    const cleanUri = customSoundUri.trim();
    return {
      soundId: 'custom',
      channelId: `deadline-alerts-custom-${hashCustomSoundUri(cleanUri)}`,
      channelName: 'Samay Alerts (Custom Audio)',
      androidSound: 'default',
      iosSound: 'default',
      customUri: cleanUri,
    };
  }
  switch (resolved) {
    case 'vuhoo_chime':
      return {
        soundId: resolved,
        channelId: 'deadline-alerts-chime',
        channelName: 'Samay Alerts (Chime)',
        androidSound: 'vuhoo_chime.wav',
        iosSound: 'vuhoo_chime.wav',
      };
    case 'vuhoo_bell':
      return {
        soundId: resolved,
        channelId: 'deadline-alerts-bell',
        channelName: 'Samay Alerts (Bell)',
        androidSound: 'vuhoo_bell.wav',
        iosSound: 'vuhoo_bell.wav',
      };
    case 'vuhoo_pulse':
      return {
        soundId: resolved,
        channelId: 'deadline-alerts-pulse',
        channelName: 'Samay Alerts (Pulse)',
        androidSound: 'vuhoo_pulse.wav',
        iosSound: 'vuhoo_pulse.wav',
      };
    case 'vuhoo_soft':
      return {
        soundId: resolved,
        channelId: 'deadline-alerts-soft',
        channelName: 'Samay Alerts (Soft)',
        androidSound: 'vuhoo_soft.wav',
        iosSound: 'vuhoo_soft.wav',
      };
    case 'silent':
      return {
        soundId: resolved,
        channelId: 'deadline-alerts-silent',
        channelName: 'Samay Alerts (Silent)',
        androidSound: null,
        iosSound: false,
      };
    case 'default':
    default:
      return {
        soundId: 'default',
        channelId: DEADLINE_CHANNEL_ID,
        channelName: 'Deadline & Course Alerts',
        androidSound: 'default',
        iosSound: 'default',
      };
  }
}

export async function previewNotificationSound(
  soundId: NotificationSoundId,
  customSoundUri?: string
): Promise<void> {
  if (soundId === 'silent') return;
  if (Platform.OS === 'android') {
    const mod = NativeModules?.DeviceReliability as
      | { playNotificationSoundPreview?: (key: string) => Promise<boolean> }
      | undefined;
    if (typeof mod?.playNotificationSoundPreview === 'function') {
      const target =
        soundId === 'custom' && customSoundUri?.trim()
          ? customSoundUri.trim()
          : soundId;
      await mod.playNotificationSoundPreview(target).catch(() => {});
    }
    return;
  }
  if (Platform.OS === 'web' && typeof window !== 'undefined') {
    try {
      if (soundId === 'custom' && customSoundUri?.trim()) {
        const audio = new Audio(customSoundUri.trim());
        void audio.play().catch(() => {});
        return;
      }
      const AudioCtx =
        (window as unknown as { AudioContext?: typeof AudioContext })
          .AudioContext ||
        (window as unknown as { webkitAudioContext?: typeof AudioContext })
          .webkitAudioContext;
      if (!AudioCtx) return;
      const ctx = new AudioCtx();
      const freqs =
        soundId === 'vuhoo_bell'
          ? [784, 1046.5]
          : soundId === 'vuhoo_pulse'
            ? [659, 988]
            : soundId === 'vuhoo_soft'
              ? [523, 659, 784]
              : [587, 880, 1175];
      freqs.forEach((f, idx) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.frequency.value = f;
        gain.gain.setValueAtTime(0.12, ctx.currentTime + idx * 0.11);
        gain.gain.exponentialRampToValueAtTime(
          0.001,
          ctx.currentTime + idx * 0.11 + 0.25
        );
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.start(ctx.currentTime + idx * 0.11);
        osc.stop(ctx.currentTime + idx * 0.11 + 0.28);
      });
    } catch {
      // ignore web audio errors
    }
  }
}

export function getActiveNotificationChannelId(
  soundId?: NotificationSoundId,
  customSoundUri?: string
): string {
  return resolveSoundChannelConfig(soundId, customSoundUri).channelId;
}

const MAX_SCHEDULED_REMINDERS = 40;
const DEDUP_WINDOW_MS = 3 * 60 * 1000;
export const ASSET_BATCH_COOLDOWN_MS = 10 * 60 * 1000;
const REMINDER_PREFS_CACHE_KEY = 'academics-hub:reminder-prefs:v1';
const DEVICE_SOUND_PREFS_KEY = 'academics-hub:device-sound-prefs:v1';
const QUIET_DIGEST_QUEUE_KEY = 'academics-hub:quiet-digest-queue:v1';
const ASSET_COOLDOWN_KEY = 'academics-hub:asset-batch-cooldown:v1';
const RECENT_ALERTS_CACHE_KEY = 'academics-hub:recent-alerts:v1';

export interface DeviceSoundPrefs {
  notificationSound: NotificationSoundId;
  customSoundUri: string;
  customSoundName: string;
}

export async function readDeviceSoundPrefs(): Promise<DeviceSoundPrefs | null> {
  try {
    const raw = await AsyncStorage.getItem(DEVICE_SOUND_PREFS_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<DeviceSoundPrefs>;
    const normalized = normalizeReminderPrefs(parsed);
    return {
      notificationSound: normalized.notificationSound,
      customSoundUri: normalized.customSoundUri,
      customSoundName: normalized.customSoundName,
    };
  } catch {
    return null;
  }
}

export async function saveDeviceSoundPrefs(
  prefs: Pick<ReminderPrefs, 'notificationSound' | 'customSoundUri' | 'customSoundName'>
): Promise<void> {
  try {
    const normalized = normalizeReminderPrefs(prefs);
    const payload: DeviceSoundPrefs = {
      notificationSound: normalized.notificationSound,
      customSoundUri: normalized.customSoundUri,
      customSoundName: normalized.customSoundName,
    };
    await AsyncStorage.setItem(DEVICE_SOUND_PREFS_KEY, JSON.stringify(payload));
  } catch {
    // ignore storage errors
  }
}

export async function mergeWithDeviceSoundPrefs(
  prefs?: Partial<ReminderPrefs> | null
): Promise<Required<ReminderPrefs>> {
  const base = normalizeReminderPrefs(prefs);
  const deviceSound = await readDeviceSoundPrefs();
  if (!deviceSound) return base;
  return normalizeReminderPrefs({
    ...base,
    notificationSound: deviceSound.notificationSound,
    customSoundUri: deviceSound.customSoundUri,
    customSoundName: deviceSound.customSoundName,
  });
}

interface QuietDigestEntry {
  kind: 'deadline' | 'asset' | 'notice';
  title: string;
  createdAt: number;
}

interface AssetCooldownState {
  lastAlertAt: number;
  suppressedCount: number;
  lastCourseCode?: string;
}

function parseHHMM(raw?: string, fallbackMinutes = 0): number {
  if (!raw || !/^\d{1,2}:\d{2}$/.test(raw.trim())) return fallbackMinutes;
  const [hStr, mStr] = raw.trim().split(':');
  const h = Number(hStr);
  const m = Number(mStr);
  if (!Number.isFinite(h) || !Number.isFinite(m) || h < 0 || h > 23 || m < 0 || m > 59) {
    return fallbackMinutes;
  }
  return h * 60 + m;
}

export function isWithinQuietHours(
  prefs?: Partial<ReminderPrefs> | null,
  date = new Date()
): boolean {
  const normalized = normalizeReminderPrefs(prefs);
  if (!normalized.quietHoursEnabled) return false;
  const startMin = parseHHMM(normalized.quietHoursStart, 23 * 60);
  const endMin = parseHHMM(normalized.quietHoursEnd, 7 * 60);
  if (startMin === endMin) return false;
  const curMin = date.getHours() * 60 + date.getMinutes();
  if (startMin > endMin) {
    return curMin >= startMin || curMin < endMin;
  }
  return curMin >= startMin && curMin < endMin;
}

export function getQuietHoursEndTimestamp(
  prefs?: Partial<ReminderPrefs> | null,
  fromMs = Date.now()
): number {
  const normalized = normalizeReminderPrefs(prefs);
  const endMin = parseHHMM(normalized.quietHoursEnd, 7 * 60);
  const endHour = Math.floor(endMin / 60);
  const endMinute = endMin % 60;
  const candidate = new Date(fromMs);
  candidate.setHours(endHour, endMinute, 0, 0);
  if (candidate.getTime() <= fromMs) {
    candidate.setDate(candidate.getDate() + 1);
  }
  return candidate.getTime();
}

export async function cacheReminderPrefs(prefs: ReminderPrefs): Promise<void> {
  try {
    const normalized = normalizeReminderPrefs(prefs);
    await AsyncStorage.setItem(
      REMINDER_PREFS_CACHE_KEY,
      JSON.stringify(normalized)
    );
  } catch {
    // ignore cache errors
  }
}

export async function readCachedReminderPrefs(): Promise<Required<ReminderPrefs>> {
  try {
    const raw = await AsyncStorage.getItem(REMINDER_PREFS_CACHE_KEY);
    const parsed = raw ? (JSON.parse(raw) as Partial<ReminderPrefs>) : null;
    return await mergeWithDeviceSoundPrefs(parsed);
  } catch {
    return mergeWithDeviceSoundPrefs(null);
  }
}

async function appendQuietDigestEntry(entry: QuietDigestEntry): Promise<void> {
  try {
    const raw = await AsyncStorage.getItem(QUIET_DIGEST_QUEUE_KEY);
    const list = raw ? (JSON.parse(raw) as QuietDigestEntry[]) : [];
    const safeList = Array.isArray(list) ? list : [];
    const cutoff = Date.now() - 24 * 60 * 60 * 1000;
    const pruned = safeList.filter((item) => item.createdAt >= cutoff);
    pruned.push(entry);
    await AsyncStorage.setItem(
      QUIET_DIGEST_QUEUE_KEY,
      JSON.stringify(pruned.slice(-30))
    );
  } catch {
    // ignore storage errors
  }
}

async function readQuietDigestQueue(): Promise<QuietDigestEntry[]> {
  try {
    const raw = await AsyncStorage.getItem(QUIET_DIGEST_QUEUE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw) as QuietDigestEntry[];
    if (!Array.isArray(parsed)) return [];
    const cutoff = Date.now() - 24 * 60 * 60 * 1000;
    return parsed.filter((item) => item.createdAt >= cutoff);
  } catch {
    return [];
  }
}

let handlerConfigured = false;
const recentAlertKeys = new Map<string, number>();

function recordMemoryAlertKey(key: string, ts = Date.now()) {
  recentAlertKeys.set(key, ts);
  if (recentAlertKeys.size > 120) {
    for (const [k, prevTs] of recentAlertKeys) {
      if (ts - prevTs >= DEDUP_WINDOW_MS) recentAlertKeys.delete(k);
    }
  }
}

export async function markAlertKeyDelivered(
  key: string | null | undefined
): Promise<void> {
  const cleanKey = typeof key === 'string' ? key.trim() : '';
  if (!cleanKey) return;
  const now = Date.now();
  recordMemoryAlertKey(cleanKey, now);
  try {
    const raw = await AsyncStorage.getItem(RECENT_ALERTS_CACHE_KEY);
    const parsed = raw ? (JSON.parse(raw) as Record<string, number>) : {};
    const next: Record<string, number> = {};
    for (const [k, ts] of Object.entries(parsed || {})) {
      if (typeof ts === 'number' && now - ts < DEDUP_WINDOW_MS) {
        next[k] = ts;
      }
    }
    next[cleanKey] = now;
    const entries = Object.entries(next)
      .sort((a, b) => b[1] - a[1])
      .slice(0, 80);
    await AsyncStorage.setItem(
      RECENT_ALERTS_CACHE_KEY,
      JSON.stringify(Object.fromEntries(entries))
    );
  } catch {
    // ignore storage errors
  }
}

async function hasStoredRecentAlertKey(cleanKey: string): Promise<boolean> {
  if (!cleanKey) return false;
  const now = Date.now();
  try {
    const raw = await AsyncStorage.getItem(RECENT_ALERTS_CACHE_KEY);
    if (!raw) return false;
    const parsed = JSON.parse(raw) as Record<string, number>;
    const storedTs = parsed?.[cleanKey];
    if (typeof storedTs === 'number' && now - storedTs < DEDUP_WINDOW_MS) {
      recordMemoryAlertKey(cleanKey, storedTs);
      return true;
    }
  } catch {
    // ignore storage errors
  }
  return false;
}

export async function hasRecentAlertKey(
  key: string | null | undefined
): Promise<boolean> {
  const cleanKey = typeof key === 'string' ? key.trim() : '';
  if (!cleanKey) return false;
  const now = Date.now();
  const memTs = recentAlertKeys.get(cleanKey);
  if (typeof memTs === 'number' && now - memTs < DEDUP_WINDOW_MS) {
    return true;
  }
  return hasStoredRecentAlertKey(cleanKey);
}

function unwrapRemoteData(
  rawData: Record<string, unknown> | undefined | null
): Record<string, unknown> {
  if (!rawData || typeof rawData !== 'object') return {};
  const body = rawData.body;
  if (typeof body === 'string') {
    try {
      const parsed = JSON.parse(body) as Record<string, unknown>;
      if (parsed && typeof parsed === 'object') {
        return { ...rawData, ...parsed };
      }
    } catch {
      // plain string body
    }
  } else if (body && typeof body === 'object') {
    return { ...rawData, ...(body as Record<string, unknown>) };
  }
  return rawData;
}

export function deriveRemotePushDedupeKey(
  rawData: Record<string, unknown> | undefined | null
): string | null {
  const data = unwrapRemoteData(rawData);
  const explicit =
    typeof data.dedupeKey === 'string' ? data.dedupeKey.trim() : '';
  if (explicit) return explicit;

  const table = String(data.table ?? '').trim();
  const kind = String(data.kind ?? '').trim().toLowerCase();
  const recordId = String(data.recordId ?? data.popupId ?? data.updateId ?? '').trim();
  if (!recordId) return null;

  if (table === 'deadlines') {
    const dueMs = Number(data.dueAtMs ?? 0) || 0;
    const dlTitle = String(data.deadlineTitle ?? '').trim();
    return dueMs > 0 || dlTitle
      ? `${recordId}:${dueMs}:${dlTitle}`
      : `deadline:${recordId}`;
  }
  if (table === 'assets') return `asset:${recordId}`;
  if (table === 'app_popups' || kind === 'admin-popup') {
    return `admin-popup:${recordId}`;
  }
  if (table === 'app_updates' || kind === 'app-update') {
    return `app-update:${recordId}`;
  }
  return `${table || kind || 'remote'}:${recordId}`;
}

async function presentForegroundRemotePush(
  notification: Notifications.Notification
): Promise<void> {
  const rawData =
    (notification.request.content.data as Record<string, unknown> | undefined) ??
    {};
  const merged = unwrapRemoteData(rawData);
  const title =
    (typeof notification.request.content.title === 'string' &&
      notification.request.content.title.trim()) ||
    String(merged.title ?? '').trim() ||
    'Samay Update';
  const body =
    (typeof notification.request.content.body === 'string' &&
      notification.request.content.body.trim()) ||
    String(merged.message ?? '').trim() ||
    'Open Samay to view details.';
  const dedupeKey = deriveRemotePushDedupeKey(merged) ?? undefined;
  const table = String(merged.table ?? '').trim();
  const kind = String(merged.kind ?? '').trim().toLowerCase();
  const quietCategory: 'deadline' | 'asset' | 'notice' =
    table === 'assets'
      ? 'asset'
      : table === 'deadlines'
        ? 'deadline'
        : 'notice';

  await sendImmediatePhoneAlert({
    title,
    body,
    dedupeKey,
    data: merged,
    bypassQuietHours: kind === 'admin-popup' || kind === 'app-update',
    quietCategory,
  });
}

function configureForegroundHandler() {
  if (Platform.OS === 'web' || handlerConfigured) return;
  handlerConfigured = true;
  Notifications.setNotificationHandler({
    handleNotification: async (notification) => {
      const trigger = notification.request.trigger as { type?: string } | null;
      if (trigger?.type === 'push') {
        // Re-route foreground FCM messages through sendImmediatePhoneAlert so they
        // always use the user's configured sound channel and share dedupe keys with Realtime.
        void presentForegroundRemotePush(notification).catch(() => {});
        return {
          shouldShowBanner: false,
          shouldShowList: false,
          shouldPlaySound: false,
          shouldSetBadge: false,
        };
      }
      return {
        shouldShowBanner: true,
        shouldShowList: true,
        shouldPlaySound: true,
        shouldSetBadge: true,
      };
    },
  });
}

export async function ensureAndroidChannel(
  soundId?: NotificationSoundId,
  customSoundUri?: string
): Promise<ReturnType<typeof resolveSoundChannelConfig>> {
  let effectiveSound = soundId;
  let effectiveCustomUri = customSoundUri;
  if (!effectiveSound || (effectiveSound === 'custom' && !effectiveCustomUri)) {
    const cached = await readCachedReminderPrefs();
    effectiveSound = effectiveSound ?? cached.notificationSound;
    effectiveCustomUri = effectiveCustomUri ?? cached.customSoundUri;
  }
  const cfg = resolveSoundChannelConfig(effectiveSound, effectiveCustomUri);
  if (Platform.OS !== 'android') return cfg;
  if (cfg.soundId === 'custom' && cfg.customUri) {
    const mod = NativeModules?.DeviceReliability as
      | {
          ensureCustomSoundChannel?: (
            channelId: string,
            channelName: string,
            fileUriOrPath: string
          ) => Promise<boolean>;
        }
      | undefined;
    if (typeof mod?.ensureCustomSoundChannel === 'function') {
      const ok = await mod
        .ensureCustomSoundChannel(cfg.channelId, cfg.channelName, cfg.customUri)
        .catch(() => false);
      if (ok) return cfg;
    }
  }
  await Notifications.setNotificationChannelAsync(cfg.channelId, {
    name: cfg.channelName,
    importance:
      cfg.soundId === 'silent'
        ? Notifications.AndroidImportance.DEFAULT
        : Notifications.AndroidImportance.MAX,
    vibrationPattern: cfg.soundId === 'silent' ? [0] : [0, 250, 200, 250],
    lightColor: '#0C2F7B',
    sound: cfg.androidSound,
    enableVibrate: cfg.soundId !== 'silent',
    showBadge: true,
  });
  // Keep default FCM push channel registered so remote FCM notifications never fall back
  if (cfg.channelId !== DEADLINE_CHANNEL_ID) {
    await Notifications.setNotificationChannelAsync(DEADLINE_CHANNEL_ID, {
      name: 'Deadline & Course Alerts',
      importance: Notifications.AndroidImportance.MAX,
      vibrationPattern: [0, 250, 200, 250],
      lightColor: '#0C2F7B',
      sound: 'vuhoo_chime.wav',
      enableVibrate: true,
      showBadge: true,
    }).catch(() => {});
  }
  return cfg;
}

export async function initializePhoneNotifications(
  askPermission = true,
  soundId?: NotificationSoundId,
  customSoundUri?: string
): Promise<boolean> {
  if (Platform.OS === 'web') return false;
  configureForegroundHandler();
  await ensureAndroidChannel(soundId, customSoundUri);

  const existing = await Notifications.getPermissionsAsync();
  let finalStatus = existing.status;
  if (finalStatus !== 'granted' && askPermission) {
    try {
      const requested = await Notifications.requestPermissionsAsync();
      finalStatus = requested.status;
    } catch {
      return false;
    }
  }
  return finalStatus === 'granted';
}

export async function requestPhoneNotificationPermission(): Promise<boolean> {
  if (Platform.OS === 'web') return false;
  configureForegroundHandler();
  await ensureAndroidChannel();

  const existing = await Notifications.getPermissionsAsync();
  if (existing.status === 'granted') return true;

  if (existing.canAskAgain !== false) {
    try {
      const requested = await Notifications.requestPermissionsAsync();
      if (requested.status === 'granted') return true;
    } catch {
      // fall through to settings
    }
  }

  await Linking.openSettings().catch(() => {});
  return false;
}

export async function sendImmediatePhoneAlert(input: {
  title: string;
  body: string;
  dedupeKey?: string;
  data?: Record<string, unknown>;
  headless?: boolean;
  reminderPrefs?: ReminderPrefs;
  bypassQuietHours?: boolean;
  quietCategory?: 'deadline' | 'asset' | 'notice';
}): Promise<boolean> {
  if (Platform.OS === 'web') return false;

  if (input.dedupeKey) {
    const now = Date.now();
    const lastSent = recentAlertKeys.get(input.dedupeKey);
    if (lastSent && now - lastSent < DEDUP_WINDOW_MS) {
      return false;
    }
    recordMemoryAlertKey(input.dedupeKey, now);
    if (await hasStoredRecentAlertKey(input.dedupeKey)) {
      return false;
    }
  }

  const prefs = input.reminderPrefs
    ? normalizeReminderPrefs(input.reminderPrefs)
    : await readCachedReminderPrefs();

  if (!input.bypassQuietHours && isWithinQuietHours(prefs)) {
    await appendQuietDigestEntry({
      kind: input.quietCategory ?? 'notice',
      title: input.title,
      createdAt: Date.now(),
    });
    return false;
  }

  const channelCfg = await ensureAndroidChannel(
    prefs.notificationSound,
    prefs.customSoundUri
  );
  const granted = await initializePhoneNotifications(
    !input.headless,
    prefs.notificationSound,
    prefs.customSoundUri
  );
  if (!granted) return false;

  await Notifications.scheduleNotificationAsync({
    content: {
      title: input.title,
      body: input.body,
      sound: channelCfg.iosSound,
      priority: Notifications.AndroidNotificationPriority.MAX,
      data: {
        kind: 'deadline-event',
        ...(input.data ?? {}),
      },
    },
    trigger:
      Platform.OS === 'android'
        ? { channelId: channelCfg.channelId }
        : null,
  });
  if (input.dedupeKey) {
    await markAlertKeyDelivered(input.dedupeKey);
  }
  return true;
}

export async function sendBatchedAssetUploadAlert(input: {
  items: {
    id: string;
    title: string;
    courseCode?: string;
    category?: string;
  }[];
  reminderPrefs?: ReminderPrefs;
  headless?: boolean;
}): Promise<boolean> {
  if (Platform.OS === 'web' || input.items.length === 0) return false;

  const prefs = input.reminderPrefs
    ? normalizeReminderPrefs(input.reminderPrefs)
    : await readCachedReminderPrefs();
  if (!prefs.instantAssetAlerts) return false;

  const unalertedItems: typeof input.items = [];
  for (const item of input.items) {
    if (!(await hasRecentAlertKey(`asset:${item.id}`))) {
      unalertedItems.push(item);
    }
  }
  if (unalertedItems.length === 0) return false;

  const now = Date.now();
  let state: AssetCooldownState = { lastAlertAt: 0, suppressedCount: 0 };
  try {
    const raw = await AsyncStorage.getItem(ASSET_COOLDOWN_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as AssetCooldownState;
      if (parsed && Number.isFinite(parsed.lastAlertAt)) {
        state = parsed;
      }
    }
  } catch {
    // ignore storage errors
  }

  const inCooldown = now - state.lastAlertAt < ASSET_BATCH_COOLDOWN_MS;
  const distinctCodes = Array.from(
    new Set(
      unalertedItems
        .map((it) => (it.courseCode || 'GEN').trim())
        .filter(Boolean)
    )
  );
  const singleCode = distinctCodes.length === 1 ? distinctCodes[0] : null;

  if (inCooldown) {
    const nextState: AssetCooldownState = {
      lastAlertAt: state.lastAlertAt,
      suppressedCount: (state.suppressedCount || 0) + unalertedItems.length,
      lastCourseCode: singleCode ?? state.lastCourseCode,
    };
    await AsyncStorage.setItem(
      ASSET_COOLDOWN_KEY,
      JSON.stringify(nextState)
    ).catch(() => {});
    await appendQuietDigestEntry({
      kind: 'asset',
      title:
        unalertedItems.length === 1
          ? unalertedItems[0].title
          : `${unalertedItems.length} files uploaded`,
      createdAt: now,
    });
    return false;
  }

  const totalCount = unalertedItems.length;
  const first = unalertedItems[0];
  const title =
    totalCount === 1
      ? `New Resource: ${first.courseCode || 'GEN'}`
      : singleCode
      ? `${totalCount} New ${singleCode} Files Uploaded`
      : `${totalCount} New Study Files Uploaded`;
  const body =
    totalCount === 1
      ? `"${first.title}" (${first.category || 'File'}) uploaded.`
      : `Latest: "${first.title}" and ${totalCount - 1} more added to Assets.`;

  const sent = await sendImmediatePhoneAlert({
    title,
    body,
    dedupeKey:
      totalCount === 1
        ? `asset:${first.id}`
        : `asset-batch:${unalertedItems.map((i) => i.id).slice(0, 5).join(',')}`,
    data: { assetId: first.id, batchedCount: totalCount },
    headless: input.headless,
    reminderPrefs: prefs,
    quietCategory: 'asset',
  });

  if (sent) {
    await Promise.all(
      unalertedItems.map((it) => markAlertKeyDelivered(`asset:${it.id}`))
    );
    await AsyncStorage.setItem(
      ASSET_COOLDOWN_KEY,
      JSON.stringify({
        lastAlertAt: now,
        suppressedCount: 0,
        lastCourseCode: singleCode ?? undefined,
      } satisfies AssetCooldownState)
    ).catch(() => {});
  }
  return sent;
}

interface PendingReminder {
  triggerAt: number;
  title: string;
  body: string;
  deadlineId: string;
  stage: '24h' | '2h' | '15m';
}

export async function syncUpcomingDeadlineAlerts(input: {
  deadlines: DeadlineItem[];
  reminderPrefs: ReminderPrefs;
  courseAlerts: Record<string, boolean>;
  headless?: boolean;
}): Promise<number> {
  if (Platform.OS === 'web') return 0;

  const normalizedPrefs = normalizeReminderPrefs(input.reminderPrefs);
  const channelCfg = await ensureAndroidChannel(
    normalizedPrefs.notificationSound,
    normalizedPrefs.customSoundUri
  );
  const granted = await initializePhoneNotifications(
    !input.headless,
    normalizedPrefs.notificationSound,
    normalizedPrefs.customSoundUri
  );
  if (!granted) return 0;

  const existing = await Notifications.getAllScheduledNotificationsAsync();
  await Promise.all(
    existing
      .filter((item) => item.content.data?.kind === 'deadline-reminder')
      .map((item) =>
        Notifications.cancelScheduledNotificationAsync(item.identifier)
      )
  );
  const now = Date.now();
  const minFutureMs = now + 5_000;
  const candidates: PendingReminder[] = [];

  for (const d of input.deadlines) {
    if (d.completed || d.dueAt <= now) continue;
    if (d.courseCode !== 'GEN' && input.courseAlerts[d.courseCode] === false) {
      continue;
    }

    if (normalizedPrefs.before24h) {
      let at24h = d.dueAt - 24 * 60 * 60 * 1000;
      if (at24h > minFutureMs) {
        if (isWithinQuietHours(normalizedPrefs, new Date(at24h))) {
          const shifted = getQuietHoursEndTimestamp(normalizedPrefs, at24h);
          if (shifted < d.dueAt - 2 * 60 * 60 * 1000) {
            at24h = shifted;
          }
        }
        candidates.push({
          triggerAt: at24h,
          deadlineId: d.id,
          stage: '24h',
          title: `24h Reminder: ${d.courseCode} ${d.type}`,
          body: `"${d.title}" is due in 24 hours (${d.submissionMode}).`,
        });
      }
    }

    if (normalizedPrefs.before2h) {
      const at2h = d.dueAt - 2 * 60 * 60 * 1000;
      if (at2h > minFutureMs) {
        candidates.push({
          triggerAt: at2h,
          deadlineId: d.id,
          stage: '2h',
          title: `Due in 2 Hours: ${d.courseCode} ${d.type}`,
          body: `"${d.title}" is due soon! Submit via ${d.submissionMode}.`,
        });
      }
    }

    if (normalizedPrefs.before24h || normalizedPrefs.before2h) {
      const at15m = d.dueAt - 15 * 60 * 1000;
      if (at15m > minFutureMs) {
        candidates.push({
          triggerAt: at15m,
          deadlineId: d.id,
          stage: '15m',
          title: `Deadline in 15 min: ${d.courseCode}`,
          body: `"${d.title}" cutoff is in 15 minutes (${d.submissionMode}).`,
        });
      }
    }
  }

  candidates.sort((a, b) => a.triggerAt - b.triggerAt);
  const limited = candidates.slice(0, MAX_SCHEDULED_REMINDERS);

  let scheduledCount = 0;
  let alarmClockAssigned = 0;

  for (const item of limited) {
    const useAlarmClock =
      Platform.OS === 'android' &&
      item.stage !== '24h' &&
      alarmClockAssigned < 4;

    if (useAlarmClock) {
      alarmClockAssigned += 1;
    }

    try {
      await Notifications.scheduleNotificationAsync({
        content: {
          title: item.title,
          body: item.body,
          sound: channelCfg.iosSound,
          priority: Notifications.AndroidNotificationPriority.MAX,
          data: {
            kind: 'deadline-reminder',
            deadlineId: item.deadlineId,
            stage: item.stage,
          },
        },
        trigger: {
          type: Notifications.SchedulableTriggerInputTypes.DATE,
          date: new Date(item.triggerAt),
          channelId: channelCfg.channelId,
          ...(Platform.OS === 'android'
            ? {
                delivery: useAlarmClock ? 'alarmClock' : 'bestEffort',
              }
            : {}),
        },
      });
      scheduledCount += 1;
    } catch {
      // Never let a single OEM AlarmManager restriction reject the scheduler batch
    }
  }

  return scheduledCount;
}

export async function sendAdminPopupPhoneAlert(
  popup: AdminPopupMessage,
  headless = false
): Promise<boolean> {
  const { title, body } = formatAdminPopupAlertContent(popup);
  return sendImmediatePhoneAlert({
    title,
    body,
    dedupeKey: `admin-popup:${popup.id}`,
    data: {
      kind: 'admin-popup',
      popupId: popup.id,
      recordId: popup.id,
      popupTitle: popup.title,
      popupMessage: popup.message,
      severity: popup.severity,
      targetRoomId: popup.targetRoomId ?? '',
      targetUserId: popup.targetUserId ?? '',
      actionLabel: popup.actionLabel ?? '',
      actionUrl: popup.actionUrl ?? '',
      imageUrl: popup.imageUrl ?? '',
    },
    headless,
  });
}

export async function sendAppUpdatePhoneAlert(
  update: AppPatchUpdate,
  headless = false
): Promise<boolean> {
  if (
    isPopupVersionLabel(update.versionLabel) ||
    update.downloadUrl.trim().startsWith('none://')
  ) {
    return false;
  }
  return sendImmediatePhoneAlert({
    title: `App Update ${update.versionLabel}: ${update.title}`,
    body: `${update.message} Tap to download from GitHub Releases.`,
    dedupeKey: `app-update:${update.id}`,
    data: {
      kind: 'app-update',
      updateId: update.id,
      versionLabel: update.versionLabel,
      title: update.title,
      message: update.message,
      downloadUrl: update.downloadUrl,
    },
    headless,
  });
}

interface NativeDeviceReliabilityStatus {
  manufacturer?: string;
  sdkInt?: number;
  ignoringBatteryOptimizations?: boolean;
  backgroundRestricted?: boolean;
  canScheduleExactAlarms?: boolean;
  hasOemAutoStartScreen?: boolean;
}

interface NativeDeviceReliabilityBridge {
  getReliabilityStatus?: () => Promise<NativeDeviceReliabilityStatus>;
  requestIgnoreBatteryOptimizations?: () => Promise<boolean>;
  requestExactAlarmPermission?: () => Promise<boolean>;
  openAutoStartSettings?: () => Promise<boolean>;
}

export interface ReliabilityPermissionStatus {
  checkedAt: number;
  nativeBridgeAvailable: boolean;
  notificationsAllowed: boolean;
  unrestrictedBatteryAllowed: boolean | null;
  backgroundAllowed: boolean;
  exactAlarmsAllowed: boolean;
  hasOemAutoStartScreen: boolean;
  manufacturer: string;
  allCriticalAllowed: boolean;
  needsAttentionCount: number;
}

function getNativeReliabilityBridge(): NativeDeviceReliabilityBridge | null {
  if (Platform.OS !== 'android') return null;
  const mod = NativeModules?.DeviceReliability as
    | NativeDeviceReliabilityBridge
    | undefined;
  return mod ?? null;
}

export async function checkReliabilityPermissions(): Promise<ReliabilityPermissionStatus> {
  const checkedAt = Date.now();
  if (Platform.OS !== 'android') {
    let notificationsAllowed = Platform.OS === 'web';
    if (Platform.OS !== 'web') {
      try {
        const perm = await Notifications.getPermissionsAsync();
        notificationsAllowed = perm.status === 'granted';
      } catch {
        notificationsAllowed = false;
      }
    }
    return {
      checkedAt,
      nativeBridgeAvailable: false,
      notificationsAllowed,
      unrestrictedBatteryAllowed: null,
      backgroundAllowed: true,
      exactAlarmsAllowed: true,
      hasOemAutoStartScreen: false,
      manufacturer: Platform.OS,
      allCriticalAllowed: notificationsAllowed,
      needsAttentionCount: notificationsAllowed ? 0 : 1,
    };
  }

  let notificationsAllowed = false;
  try {
    const perm = await Notifications.getPermissionsAsync();
    notificationsAllowed = perm.status === 'granted';
  } catch {
    notificationsAllowed = false;
  }

  let backgroundTaskAllowed = true;
  try {
    const bgStatus = await BackgroundTask.getStatusAsync();
    backgroundTaskAllowed =
      bgStatus !== BackgroundTask.BackgroundTaskStatus.Restricted;
  } catch {
    backgroundTaskAllowed = true;
  }

  const bridge = getNativeReliabilityBridge();
  let nativeStatus: NativeDeviceReliabilityStatus | null = null;
  if (bridge?.getReliabilityStatus) {
    try {
      nativeStatus = await bridge.getReliabilityStatus();
    } catch {
      nativeStatus = null;
    }
  }

  const nativeBridgeAvailable = nativeStatus !== null;
  const exactAlarmsAllowed = nativeStatus
    ? nativeStatus.canScheduleExactAlarms !== false
    : true;
  const manufacturer =
    typeof nativeStatus?.manufacturer === 'string' &&
    nativeStatus.manufacturer.trim()
      ? nativeStatus.manufacturer.trim()
      : 'Android';

  let needsAttentionCount = 0;
  if (!notificationsAllowed) needsAttentionCount += 1;
  if (!exactAlarmsAllowed) needsAttentionCount += 1;

  return {
    checkedAt,
    nativeBridgeAvailable,
    notificationsAllowed,
    unrestrictedBatteryAllowed: null,
    backgroundAllowed: true,
    exactAlarmsAllowed,
    hasOemAutoStartScreen: false,
    manufacturer,
    allCriticalAllowed: needsAttentionCount === 0,
    needsAttentionCount,
  };
}

export async function requestUnrestrictedBatteryPermission(): Promise<boolean> {
  await Linking.openSettings().catch(() => {});
  return false;
}

export async function requestExactAlarmPermission(): Promise<boolean> {
  if (Platform.OS !== 'android') return true;

  const bridge = getNativeReliabilityBridge();
  if (bridge?.requestExactAlarmPermission) {
    try {
      return await bridge.requestExactAlarmPermission();
    } catch {
      // fall through to App Info
    }
  }
  await Linking.openSettings().catch(() => {});
  return false;
}

export async function openAutoStartSettings(): Promise<boolean> {
  await Linking.openSettings().catch(() => {});
  return false;
}

export async function openAndroidBackgroundWhitelistSettings(): Promise<void> {
  await Linking.openSettings().catch(() => {});
}

export async function getSupportedDevicePushTokens(): Promise<{
  expoPushToken: string | null;
  devicePushToken: string | null;
  appVersion: string;
}> {
  const appVersion = getInstalledAppVersion();
  if (Platform.OS === 'web') {
    return { expoPushToken: null, devicePushToken: null, appVersion };
  }

  await initializePhoneNotifications(false).catch(() => false);

  let devicePushToken: string | null = null;
  let expoPushToken: string | null = null;

  try {
    const nativeToken = await Notifications.getDevicePushTokenAsync();
    if (typeof nativeToken?.data === 'string' && nativeToken.data.trim()) {
      devicePushToken = nativeToken.data.trim();
    }
  } catch {
    // Firebase google-services.json not configured on device yet; ignore safely
  }

  try {
    const projectId =
      Constants.expoConfig?.extra?.eas?.projectId ??
      (Constants as { easConfig?: { projectId?: string } }).easConfig?.projectId;
    const expoRes = await Notifications.getExpoPushTokenAsync(
      projectId ? { projectId } : undefined
    );
    if (typeof expoRes?.data === 'string' && expoRes.data.trim()) {
      expoPushToken = expoRes.data.trim();
    }
  } catch {
    // Expo projectId or FCM not configured yet; ignore safely
  }

  return { expoPushToken, devicePushToken, appVersion };
}

export async function buildMorningDigestSummary(input: {
  deadlines: DeadlineItem[];
  assets: AssetItem[];
  courseAlerts: Record<string, boolean>;
  targetDate?: Date;
}): Promise<{ title: string; body: string; dueTodayCount: number; recentAssetCount: number }> {
  const refDate = input.targetDate ?? new Date();
  const dayStart = new Date(refDate);
  dayStart.setHours(0, 0, 0, 0);
  const dayEnd = new Date(refDate);
  dayEnd.setHours(23, 59, 59, 999);

  const dueToday = input.deadlines.filter((d) => {
    if (d.completed) return false;
    if (d.courseCode !== 'GEN' && input.courseAlerts[d.courseCode] === false) {
      return false;
    }
    return d.dueAt >= dayStart.getTime() && d.dueAt <= dayEnd.getTime();
  });

  const recentAssets = input.assets.filter((a) => {
    const label = (a.uploadedAt || '').toLowerCase();
    return (
      label.includes('just now') ||
      label.includes('m ago') ||
      label.includes('h ago') ||
      label.includes('yesterday')
    );
  });

  const queuedQuiet = await readQuietDigestQueue();
  const quietAssetCount = queuedQuiet.filter((q) => q.kind === 'asset').length;
  const effectiveAssetCount = Math.max(recentAssets.length, quietAssetCount);

  const parts: string[] = [];
  if (dueToday.length > 0) {
    parts.push(
      `${dueToday.length} ${dueToday.length === 1 ? 'deadline' : 'deadlines'} due today`
    );
  } else {
    parts.push('No deadlines due today');
  }

  if (effectiveAssetCount > 0) {
    parts.push(
      `${effectiveAssetCount} new ${effectiveAssetCount === 1 ? 'file' : 'files'} added recently`
    );
  }

  if (dueToday.length > 0) {
    const first = dueToday[0];
    parts.push(`Next: ${first.courseCode} ${first.title}`);
  }

  return {
    title: 'Morning Briefing • Samay',
    body: parts.join(' • '),
    dueTodayCount: dueToday.length,
    recentAssetCount: effectiveAssetCount,
  };
}

export async function syncMorningDigestAlert(input: {
  deadlines: DeadlineItem[];
  assets: AssetItem[];
  reminderPrefs: ReminderPrefs;
  courseAlerts: Record<string, boolean>;
  headless?: boolean;
}): Promise<boolean> {
  if (Platform.OS === 'web') return false;

  const prefs = normalizeReminderPrefs(input.reminderPrefs);
  const granted = await initializePhoneNotifications(
    !input.headless,
    prefs.notificationSound,
    prefs.customSoundUri
  );
  if (!granted) return false;

  const existing = await Notifications.getAllScheduledNotificationsAsync();
  await Promise.all(
    existing
      .filter((item) => item.content.data?.kind === 'morning-digest')
      .map((item) =>
        Notifications.cancelScheduledNotificationAsync(item.identifier)
      )
  );

  if (!prefs.morningDigestEnabled) return false;

  const digestMin = parseHHMM(prefs.morningDigestTime, 8 * 60);
  const digestHour = Math.floor(digestMin / 60);
  const digestMinute = digestMin % 60;

  const nextTrigger = new Date();
  nextTrigger.setHours(digestHour, digestMinute, 0, 0);
  if (nextTrigger.getTime() <= Date.now() + 10_000) {
    nextTrigger.setDate(nextTrigger.getDate() + 1);
  }

  const summary = await buildMorningDigestSummary({
    deadlines: input.deadlines,
    assets: input.assets,
    courseAlerts: input.courseAlerts,
    targetDate: nextTrigger,
  });

  const channelCfg = await ensureAndroidChannel(
    prefs.notificationSound,
    prefs.customSoundUri
  );
  await Notifications.scheduleNotificationAsync({
    content: {
      title: summary.title,
      body: summary.body,
      sound: channelCfg.iosSound,
      priority: Notifications.AndroidNotificationPriority.DEFAULT,
      data: {
        kind: 'morning-digest',
      },
    },
    trigger: {
      type: Notifications.SchedulableTriggerInputTypes.DATE,
      date: nextTrigger,
      channelId: channelCfg.channelId,
    },
  });

  return true;
}

export async function sendMorningDigestPreview(input: {
  deadlines: DeadlineItem[];
  assets: AssetItem[];
  courseAlerts: Record<string, boolean>;
}): Promise<{ sent: boolean; summaryBody: string }> {
  const summary = await buildMorningDigestSummary({
    deadlines: input.deadlines,
    assets: input.assets,
    courseAlerts: input.courseAlerts,
    targetDate: new Date(),
  });
  const sent = await sendImmediatePhoneAlert({
    title: summary.title,
    body: summary.body,
    bypassQuietHours: true,
    data: { kind: 'morning-digest' },
  });
  return { sent, summaryBody: summary.body };
}
