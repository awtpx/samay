import AsyncStorage from '@react-native-async-storage/async-storage';
import { NativeModules, Platform } from 'react-native';
import {
  AttendanceSnapshot,
  DEFAULT_ATTENDANCE_TARGET,
} from '@/lib/attendance';

const ATTENDANCE_SNAPSHOT_PREFIX = 'academics-hub:attendance-snapshot:v2:';
const ATTENDANCE_TARGET_PREFIX = 'academics-hub:attendance-target:v2:';
const CUE_CREDENTIALS_PREFIX = 'academics-hub:cue-creds:v2:';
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

async function migrateCueCredentialsIfNeeded(
  storageKey: string,
  plainJson: string
): Promise<void> {
  const bridge = getSecretCipherBridge();
  if (typeof bridge?.encryptSecret !== 'function') return;
  try {
    const encrypted = await encryptVaultPayload(plainJson);
    if (encrypted.startsWith(ENC_PREFIX)) {
      await AsyncStorage.setItem(storageKey, encrypted);
    }
  } catch {
    // Ignore non-fatal migration errors
  }
}

export interface CueCredentials {
  username: string;
  password: string;
  savedAt: number;
}

export async function readCueCredentials(
  userId: string
): Promise<CueCredentials | null> {
  if (!userId.trim()) return null;
  const storageKey = `${CUE_CREDENTIALS_PREFIX}${userId}`;
  try {
    const raw = await AsyncStorage.getItem(storageKey);
    if (!raw) return null;
    const isEncrypted = raw.startsWith(ENC_PREFIX);
    const jsonText = isEncrypted
      ? await decryptVaultPayload(raw.slice(ENC_PREFIX.length))
      : raw;
    if (!jsonText) return null;
    const parsed = JSON.parse(jsonText) as Partial<CueCredentials>;
    if (
      !parsed ||
      typeof parsed.username !== 'string' ||
      !parsed.username.trim() ||
      typeof parsed.password !== 'string' ||
      !parsed.password
    ) {
      return null;
    }
    const creds: CueCredentials = {
      username: parsed.username.trim(),
      password: parsed.password,
      savedAt: typeof parsed.savedAt === 'number' ? parsed.savedAt : Date.now(),
    };
    if (!isEncrypted) {
      await migrateCueCredentialsIfNeeded(storageKey, JSON.stringify(creds));
    }
    return creds;
  } catch {
    return null;
  }
}

export async function writeCueCredentials(
  userId: string,
  creds: { username: string; password: string }
): Promise<void> {
  if (!userId.trim() || !creds.username.trim() || !creds.password) return;
  try {
    const payload: CueCredentials = {
      username: creds.username.trim(),
      password: creds.password,
      savedAt: Date.now(),
    };
    const serialized = await encryptVaultPayload(JSON.stringify(payload));
    await AsyncStorage.setItem(
      `${CUE_CREDENTIALS_PREFIX}${userId}`,
      serialized
    );
  } catch {
    // ignore storage errors
  }
}

export async function clearCueCredentials(userId: string): Promise<void> {
  if (!userId.trim()) return;
  try {
    await AsyncStorage.removeItem(`${CUE_CREDENTIALS_PREFIX}${userId}`);
  } catch {
    // ignore cleanup failures
  }
}

export async function readAttendanceSnapshot(
  userId: string
): Promise<AttendanceSnapshot | null> {
  if (!userId.trim()) return null;
  try {
    const raw = await AsyncStorage.getItem(
      `${ATTENDANCE_SNAPSHOT_PREFIX}${userId}`
    );
    if (!raw) return null;
    const parsed = JSON.parse(raw) as AttendanceSnapshot;
    if (
      !parsed ||
      parsed.userId !== userId ||
      !Array.isArray(parsed.subjects)
    ) {
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

export async function writeAttendanceSnapshot(
  snapshot: AttendanceSnapshot
): Promise<void> {
  if (!snapshot.userId.trim()) return;
  try {
    await AsyncStorage.setItem(
      `${ATTENDANCE_SNAPSHOT_PREFIX}${snapshot.userId}`,
      JSON.stringify(snapshot)
    );
  } catch {
    // ignore storage quota errors
  }
}

export async function clearAttendanceSnapshot(userId: string): Promise<void> {
  if (!userId.trim()) return;
  try {
    await AsyncStorage.removeItem(`${ATTENDANCE_SNAPSHOT_PREFIX}${userId}`);
  } catch {
    // ignore cleanup failures
  }
}

export async function readAttendanceTarget(userId: string): Promise<number> {
  if (!userId.trim()) return DEFAULT_ATTENDANCE_TARGET;
  try {
    const raw = await AsyncStorage.getItem(
      `${ATTENDANCE_TARGET_PREFIX}${userId}`
    );
    const parsed = Number(raw);
    if (Number.isFinite(parsed) && parsed >= 50 && parsed <= 99) {
      return parsed;
    }
    return DEFAULT_ATTENDANCE_TARGET;
  } catch {
    return DEFAULT_ATTENDANCE_TARGET;
  }
}

export async function writeAttendanceTarget(
  userId: string,
  targetPercent: number
): Promise<void> {
  if (!userId.trim()) return;
  try {
    await AsyncStorage.setItem(
      `${ATTENDANCE_TARGET_PREFIX}${userId}`,
      String(Math.round(targetPercent))
    );
  } catch {
    // ignore storage errors
  }
}
