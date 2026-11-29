import AsyncStorage from '@react-native-async-storage/async-storage';
import { NativeModules, Platform } from 'react-native';
import {
  AppPatchUpdate,
  AssetItem,
  ClassRoom,
  CourseInfo,
  DeadlineItem,
  RoomMember,
  RoomParticipant,
  UserRole,
} from '@/constants/mockData';
import type { UserProfileRecord } from '@/lib/academicService';
import type { ReminderPrefs } from '@/lib/network';

const UI_CACHE_PREFIX = 'academics-hub:ui-cache:v1:';
const LAST_ACTIVE_USER_ID_KEY = 'academics-hub:last-active-user-id:v1';
const AUTH_VAULT_KEY = 'academics-hub:auth-vault:v1';
const DISMISSED_UPDATE_KEY = 'academics-hub:dismissed-patch-id:v1';
const RELIABILITY_SNOOZE_KEY = 'academics-hub:reliability-snooze-until:v1';
const DISMISSED_POPUPS_PREFIX = 'academics-hub:dismissed-popups:v1:';
const PENDING_COMPLETIONS_PREFIX = 'academics-hub:pending-completions:v1:';

function extractUserIdFromSupabaseAuthRaw(raw: string | null): string | null {
  if (!raw) return null;
  try {
    const parsed = JSON.parse(raw) as {
      user?: { id?: unknown };
      currentSession?: { user?: { id?: unknown } };
    };
    const uid = parsed?.user?.id ?? parsed?.currentSession?.user?.id;
    return typeof uid === 'string' && uid.trim() ? uid.trim() : null;
  } catch {
    return null;
  }
}

export async function readLastActiveUserId(): Promise<string | null> {
  try {
    const stored = await AsyncStorage.getItem(LAST_ACTIVE_USER_ID_KEY);
    if (stored && stored.trim()) return stored.trim();

    if (Platform.OS === 'web' && typeof window !== 'undefined') {
      for (let i = 0; i < window.localStorage.length; i += 1) {
        const key = window.localStorage.key(i);
        if (key && key.startsWith('sb-') && key.endsWith('-auth-token')) {
          const uid = extractUserIdFromSupabaseAuthRaw(
            window.localStorage.getItem(key)
          );
          if (uid) return uid;
        }
      }
      return null;
    }

    const keys = await AsyncStorage.getAllKeys();
    const authKey = keys.find(
      (k) => k.startsWith('sb-') && k.endsWith('-auth-token')
    );
    if (!authKey) return null;
    return extractUserIdFromSupabaseAuthRaw(await AsyncStorage.getItem(authKey));
  } catch {
    return null;
  }
}

export async function writeLastActiveUserId(userId: string): Promise<void> {
  try {
    if (userId.trim()) {
      await AsyncStorage.setItem(LAST_ACTIVE_USER_ID_KEY, userId.trim());
    }
  } catch {
    // ignore storage errors
  }
}

export async function clearLastActiveUserId(): Promise<void> {
  try {
    await AsyncStorage.removeItem(LAST_ACTIVE_USER_ID_KEY);
  } catch {
    // ignore cleanup failures
  }
}

const ENC_PREFIX = 'enc:';

interface SecretCipherBridge {
  encryptSecret?: (plain: string) => Promise<string>;
  decryptSecret?: (cipher: string) => Promise<string>;
}

function getSecretCipherBridge(): SecretCipherBridge | null {
  if (Platform.OS === 'web') return null;
  const mod = NativeModules?.DeviceReliability as SecretCipherBridge | undefined;
  return mod ?? null;
}

async function encryptVaultPayload(plainJson: string): Promise<string> {
  const bridge = getSecretCipherBridge();
  if (typeof bridge?.encryptSecret === 'function') {
    try {
      const cipher = await bridge.encryptSecret(plainJson);
      if (typeof cipher === 'string' && cipher.length > 0) {
        return `${ENC_PREFIX}${cipher}`;
      }
    } catch {
      // Fall back to plaintext JSON if hardware-backed encryption fails
    }
  }
  return plainJson;
}

async function decryptVaultPayload(cipher: string): Promise<string | null> {
  if (!cipher) return null;
  const bridge = getSecretCipherBridge();
  if (typeof bridge?.decryptSecret !== 'function') return null;
  try {
    const plain = await bridge.decryptSecret(cipher);
    return typeof plain === 'string' && plain.length > 0 ? plain : null;
  } catch {
    return null;
  }
}

async function migrateAuthVaultIfNeeded(plainJson: string): Promise<void> {
  const bridge = getSecretCipherBridge();
  if (typeof bridge?.encryptSecret !== 'function') return;
  try {
    const encrypted = await encryptVaultPayload(plainJson);
    if (encrypted.startsWith(ENC_PREFIX)) {
      await AsyncStorage.setItem(AUTH_VAULT_KEY, encrypted);
    }
  } catch {
    // Ignore non-fatal migration errors
  }
}

export interface AuthVaultRecord {
  userId: string;
  email: string;
  password?: string;
  accessToken?: string;
  refreshToken?: string;
  expiresAt?: number;
  savedAt: number;
}

export async function readAuthVaultRecord(): Promise<AuthVaultRecord | null> {
  try {
    const raw = await AsyncStorage.getItem(AUTH_VAULT_KEY);
    if (!raw) return null;
    const isEncrypted = raw.startsWith(ENC_PREFIX);
    const jsonText = isEncrypted
      ? await decryptVaultPayload(raw.slice(ENC_PREFIX.length))
      : raw;
    if (!jsonText) {
      if (isEncrypted) {
        await AsyncStorage.removeItem(AUTH_VAULT_KEY).catch(() => {});
      }
      return null;
    }
    const parsed = JSON.parse(jsonText) as Partial<AuthVaultRecord>;
    if (!parsed || typeof parsed.userId !== 'string' || !parsed.userId.trim()) {
      return null;
    }
    const record: AuthVaultRecord = {
      userId: parsed.userId.trim(),
      email: typeof parsed.email === 'string' ? parsed.email.trim() : '',
      password:
        Platform.OS === 'web'
          ? undefined
          : typeof parsed.password === 'string'
            ? parsed.password
            : undefined,
      accessToken:
        typeof parsed.accessToken === 'string' ? parsed.accessToken : undefined,
      refreshToken:
        typeof parsed.refreshToken === 'string' ? parsed.refreshToken : undefined,
      expiresAt:
        typeof parsed.expiresAt === 'number' ? parsed.expiresAt : undefined,
      savedAt: typeof parsed.savedAt === 'number' ? parsed.savedAt : Date.now(),
    };
    if (!isEncrypted) {
      await migrateAuthVaultIfNeeded(JSON.stringify(record));
    }
    return record;
  } catch {
    return null;
  }
}

export async function writeAuthVaultRecord(
  record: AuthVaultRecord
): Promise<void> {
  try {
    if (!record.userId?.trim()) return;
    const sanitizedRecord: AuthVaultRecord =
      Platform.OS === 'web'
        ? { ...record, password: undefined }
        : record;
    const serialized = await encryptVaultPayload(JSON.stringify(sanitizedRecord));
    await Promise.all([
      AsyncStorage.setItem(AUTH_VAULT_KEY, serialized),
      writeLastActiveUserId(record.userId.trim()),
    ]);
  } catch {
    // ignore storage errors
  }
}

export async function updateAuthVaultSession(session: {
  user?: { id?: string; email?: string | null };
  access_token?: string;
  refresh_token?: string;
  expires_at?: number;
} | null): Promise<void> {
  if (!session?.user?.id) return;
  try {
    const existing = await readAuthVaultRecord();
    const sameUser = existing && existing.userId === session.user.id;
    const nextEmail =
      session.user.email?.trim() || (sameUser ? existing.email : '') || '';
    const nextAccess =
      session.access_token || (sameUser ? existing.accessToken : undefined);
    const nextRefresh =
      session.refresh_token || (sameUser ? existing.refreshToken : undefined);
    const nextExpires =
      session.expires_at ?? (sameUser ? existing.expiresAt : undefined);
    const hasLegacyWebPassword =
      Platform.OS === 'web' && typeof existing?.password === 'string';
    if (
      sameUser &&
      !hasLegacyWebPassword &&
      existing.email === nextEmail &&
      existing.accessToken === nextAccess &&
      existing.refreshToken === nextRefresh &&
      existing.expiresAt === nextExpires
    ) {
      return;
    }
    const next: AuthVaultRecord = {
      userId: session.user.id,
      email: nextEmail,
      password:
        Platform.OS === 'web'
          ? undefined
          : sameUser
            ? existing.password
            : undefined,
      accessToken: nextAccess,
      refreshToken: nextRefresh,
      expiresAt: nextExpires,
      savedAt: Date.now(),
    };
    await writeAuthVaultRecord(next);
  } catch {
    // ignore storage errors
  }
}

export async function clearAuthVaultRecord(): Promise<void> {
  try {
    await AsyncStorage.removeItem(AUTH_VAULT_KEY);
  } catch {
    // ignore cleanup failures
  }
}

export interface CachedAppSnapshot {
  userId: string;
  profile: UserProfileRecord;
  role: UserRole;
  courseAlerts: Record<string, boolean>;
  reminderPrefs: ReminderPrefs;
  deadlines: DeadlineItem[];
  assets: AssetItem[];
  subjects: CourseInfo[];
  rooms: ClassRoom[];
  participants: RoomParticipant[];
  roomMembers?: RoomMember[];
  latestPatchUpdate: AppPatchUpdate | null;
  savedAt: number;
}

export async function readCachedAppState(
  userId: string
): Promise<CachedAppSnapshot | null> {
  try {
    const raw = await AsyncStorage.getItem(`${UI_CACHE_PREFIX}${userId}`);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as CachedAppSnapshot;
    if (!parsed || parsed.userId !== userId) return null;
    return parsed;
  } catch {
    return null;
  }
}

export async function writeCachedAppState(
  userId: string,
  snapshot: CachedAppSnapshot
): Promise<void> {
  try {
    await Promise.all([
      AsyncStorage.setItem(
        `${UI_CACHE_PREFIX}${userId}`,
        JSON.stringify(snapshot)
      ),
      writeLastActiveUserId(userId),
    ]);
  } catch {
    // ignore storage quota errors
  }
}

export async function clearCachedAppState(userId?: string): Promise<void> {
  try {
    await clearLastActiveUserId();
    if (userId) {
      await AsyncStorage.removeItem(`${UI_CACHE_PREFIX}${userId}`);
    }
  } catch {
    // ignore cleanup failures
  }
}

export async function getDismissedUpdateId(): Promise<string | null> {
  try {
    return await AsyncStorage.getItem(DISMISSED_UPDATE_KEY);
  } catch {
    return null;
  }
}

export async function setDismissedUpdateId(updateId: string): Promise<void> {
  try {
    await AsyncStorage.setItem(DISMISSED_UPDATE_KEY, updateId);
  } catch {
    // ignore storage errors
  }
}

export async function getReliabilityPromptSnoozedUntil(): Promise<number> {
  try {
    const raw = await AsyncStorage.getItem(RELIABILITY_SNOOZE_KEY);
    const ts = Number(raw || 0);
    return Number.isFinite(ts) ? ts : 0;
  } catch {
    return 0;
  }
}

export async function setReliabilityPromptSnoozedUntil(
  timestampMs: number
): Promise<void> {
  try {
    await AsyncStorage.setItem(RELIABILITY_SNOOZE_KEY, String(timestampMs));
  } catch {
    // ignore storage errors
  }
}

export async function getDismissedPopupIds(userId: string): Promise<Set<string>> {
  try {
    const raw = await AsyncStorage.getItem(`${DISMISSED_POPUPS_PREFIX}${userId}`);
    if (!raw) return new Set();
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed)
      ? new Set(parsed.filter((v): v is string => typeof v === 'string'))
      : new Set();
  } catch {
    return new Set();
  }
}

export async function addDismissedPopupId(
  userId: string,
  popupId: string
): Promise<void> {
  try {
    const current = await getDismissedPopupIds(userId);
    current.add(popupId);
    const trimmed = Array.from(current).slice(-60);
    await AsyncStorage.setItem(
      `${DISMISSED_POPUPS_PREFIX}${userId}`,
      JSON.stringify(trimmed)
    );
  } catch {
    // ignore storage errors
  }
}

export interface PendingDeadlineCompletion {
  deadlineId: string;
  completed: boolean;
  updatedAt: number;
}

export async function readPendingCompletions(
  userId: string
): Promise<PendingDeadlineCompletion[]> {
  try {
    const raw = await AsyncStorage.getItem(
      `${PENDING_COMPLETIONS_PREFIX}${userId}`
    );
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) return [];
    return parsed.filter(
      (item): item is PendingDeadlineCompletion =>
        item &&
        typeof item.deadlineId === 'string' &&
        typeof item.completed === 'boolean' &&
        typeof item.updatedAt === 'number'
    );
  } catch {
    return [];
  }
}

export async function upsertPendingCompletion(
  userId: string,
  deadlineId: string,
  completed: boolean
): Promise<PendingDeadlineCompletion[]> {
  const existing = await readPendingCompletions(userId);
  const filtered = existing.filter((item) => item.deadlineId !== deadlineId);
  const next = [
    ...filtered,
    { deadlineId, completed, updatedAt: Date.now() },
  ];
  try {
    await AsyncStorage.setItem(
      `${PENDING_COMPLETIONS_PREFIX}${userId}`,
      JSON.stringify(next)
    );
  } catch {
    // ignore storage quota errors
  }
  return next;
}

export async function removePendingCompletions(
  userId: string,
  deadlineIds: string[]
): Promise<PendingDeadlineCompletion[]> {
  if (deadlineIds.length === 0) return readPendingCompletions(userId);
  const dropSet = new Set(deadlineIds);
  const existing = await readPendingCompletions(userId);
  const next = existing.filter((item) => !dropSet.has(item.deadlineId));
  try {
    if (next.length === 0) {
      await AsyncStorage.removeItem(`${PENDING_COMPLETIONS_PREFIX}${userId}`);
    } else {
      await AsyncStorage.setItem(
        `${PENDING_COMPLETIONS_PREFIX}${userId}`,
        JSON.stringify(next)
      );
    }
  } catch {
    // ignore storage errors
  }
  return next;
}

export function applyPendingCompletionsToDeadlines(
  deadlines: DeadlineItem[],
  pending: PendingDeadlineCompletion[]
): DeadlineItem[] {
  if (pending.length === 0) return deadlines;
  const map = new Map(pending.map((p) => [p.deadlineId, p.completed]));
  return deadlines.map((d) =>
    map.has(d.id) ? { ...d, completed: map.get(d.id)! } : d
  );
}
