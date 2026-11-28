import AsyncStorage from '@react-native-async-storage/async-storage';

const FOCUS_MINUTES_PREFIX = 'vuhoo:focus-minutes:v1:';
const ACTIVE_SPRINT_PREFIX = 'vuhoo:active-sprint:v1:';

export interface ActiveFocusSprint {
  deadlineId: string;
  deadlineTitle: string;
  durationMinutes: number;
  remainingSeconds: number;
  running: boolean;
  endsAtMs: number | null;
  scheduledNotificationId?: string | null;
}

export async function readFocusMinutes(userId: string): Promise<number> {
  if (!userId) return 0;
  try {
    const raw = await AsyncStorage.getItem(`${FOCUS_MINUTES_PREFIX}${userId}`);
    const parsed = raw ? Number(raw) : 0;
    return Number.isFinite(parsed) && parsed > 0 ? Math.round(parsed) : 0;
  } catch {
    return 0;
  }
}

export async function writeFocusMinutes(
  userId: string,
  totalMinutes: number
): Promise<void> {
  if (!userId) return;
  try {
    await AsyncStorage.setItem(
      `${FOCUS_MINUTES_PREFIX}${userId}`,
      String(Math.max(0, Math.round(totalMinutes)))
    );
  } catch {
    // ignore storage errors
  }
}

export async function readActiveFocusSprint(
  userId: string
): Promise<ActiveFocusSprint | null> {
  if (!userId) return null;
  try {
    const raw = await AsyncStorage.getItem(`${ACTIVE_SPRINT_PREFIX}${userId}`);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as ActiveFocusSprint;
    if (!parsed || !parsed.deadlineId) return null;
    return parsed;
  } catch {
    return null;
  }
}

export async function writeActiveFocusSprint(
  userId: string,
  sprint: ActiveFocusSprint | null
): Promise<void> {
  if (!userId) return;
  try {
    if (!sprint) {
      await AsyncStorage.removeItem(`${ACTIVE_SPRINT_PREFIX}${userId}`);
      return;
    }
    await AsyncStorage.setItem(
      `${ACTIVE_SPRINT_PREFIX}${userId}`,
      JSON.stringify(sprint)
    );
  } catch {
    // ignore storage errors
  }
}
