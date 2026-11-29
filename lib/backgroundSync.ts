import AsyncStorage from '@react-native-async-storage/async-storage';
import * as BackgroundTask from 'expo-background-task';
import * as Notifications from 'expo-notifications';
import * as TaskManager from 'expo-task-manager';
import { Platform } from 'react-native';
import { AssetItem, DeadlineItem, UserRole } from '@/constants/mockData';
import {
  fetchAdminPopupsRemote,
  fetchAssetsRemote,
  fetchDeadlinesForUser,
  fetchLatestAppUpdateRemote,
  fetchSubjectsRemote,
  fetchUserProfile,
  toggleDeadlineCompletionRemote,
} from '@/lib/academicService';
import {
  applyPendingCompletionsToDeadlines,
  readAuthVaultRecord,
  readCachedAppState,
  readPendingCompletions,
  removePendingCompletions,
  updateAuthVaultSession,
  writeCachedAppState,
} from '@/lib/appCache';
import { isRemoteUpdateNewer } from '@/lib/appVersion';
import { getCachedAssetIds } from '@/lib/offlineAssets';
import { filterActiveDeadlines } from '@/utils/time';
import { ReminderPrefs } from '@/lib/network';
import {
  cacheReminderPrefs,
  cancelMorningDigestAlerts,
  deriveRemotePushDedupeKey,
  markAlertKeyDelivered,
  mergeWithDeviceSoundPrefs,
  sendAdminPopupPhoneAlert,
  sendAppUpdatePhoneAlert,
  sendBatchedAssetUploadAlert,
  sendImmediatePhoneAlert,
  syncUpcomingDeadlineAlerts,
} from '@/lib/notifications';
import { isSupabaseConfigured, supabase } from '@/lib/supabase';

export const BACKGROUND_SYNC_TASK = 'academics-hub-background-sync';
export const BACKGROUND_NOTIFICATION_TASK =
  'academics-hub-remote-sync-notification';
const STORAGE_KEY = 'academics-hub:bg-sync-state:v1';
const MIN_INTERVAL_MINUTES = 15;
const EMPTY_OFFLINE_SET = new Set<string>();

export interface DeadlineSnapshotEntry {
  title: string;
  dueAt: number;
  submissionMode: string;
}

export interface PersistedSyncState {
  userId: string;
  roomId?: string;
  role: UserRole;
  courseAlerts: Record<string, boolean>;
  reminderPrefs: ReminderPrefs;
  deadlines: Record<string, DeadlineSnapshotEntry>;
  assetIds: string[];
  latestUpdateId?: string | null;
  popupIds?: string[];
  lastSyncedAt: number;
}

export function buildDeadlineSnapshotRecord(
  deadlines: DeadlineItem[]
): Record<string, DeadlineSnapshotEntry> {
  const map: Record<string, DeadlineSnapshotEntry> = {};
  for (const d of deadlines) {
    map[d.id] = {
      title: d.title,
      dueAt: d.dueAt,
      submissionMode: d.submissionMode,
    };
  }
  return map;
}

export async function readPersistedSyncState(): Promise<PersistedSyncState | null> {
  try {
    const raw = await AsyncStorage.getItem(STORAGE_KEY);
    if (!raw) return null;
    return JSON.parse(raw) as PersistedSyncState;
  } catch {
    return null;
  }
}

export async function persistBackgroundSyncSnapshot(input: {
  userId: string;
  roomId?: string;
  role: UserRole;
  courseAlerts: Record<string, boolean>;
  reminderPrefs: ReminderPrefs;
  deadlines: DeadlineItem[];
  assets: AssetItem[];
  latestUpdateId?: string | null;
  popupIds?: string[];
}): Promise<number> {
  const now = Date.now();
  const state: PersistedSyncState = {
    userId: input.userId,
    roomId: input.roomId,
    role: input.role,
    courseAlerts: input.courseAlerts,
    reminderPrefs: input.reminderPrefs,
    deadlines: buildDeadlineSnapshotRecord(input.deadlines),
    assetIds: input.assets.slice(0, 60).map((a) => a.id),
    latestUpdateId: input.latestUpdateId ?? null,
    popupIds: input.popupIds,
    lastSyncedAt: now,
  };
  await AsyncStorage.setItem(STORAGE_KEY, JSON.stringify(state)).catch(() => {});
  return now;
}

export async function clearBackgroundSyncState(): Promise<void> {
  await AsyncStorage.removeItem(STORAGE_KEY).catch(() => {});
}

function formatDueShort(dueAt: number): string {
  const d = new Date(dueAt);
  if (Number.isNaN(d.getTime())) return 'soon';
  return d.toLocaleString(undefined, {
    month: 'short',
    day: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
  });
}

export async function runBackgroundDeadlineSync(options?: {
  emitDiffAlerts?: boolean;
  force?: boolean;
}): Promise<BackgroundTask.BackgroundTaskResult> {
  if (!isSupabaseConfigured || Platform.OS === 'web') {
    return BackgroundTask.BackgroundTaskResult.Success;
  }

  const emitDiffAlerts = options?.emitDiffAlerts !== false;

  try {
    let {
      data: { session },
    } = await supabase.auth.getSession();

    if (!session?.user?.id) {
      const vault = await readAuthVaultRecord();
      if (vault?.email && vault.password) {
        const res = await supabase.auth
          .signInWithPassword({
            email: vault.email,
            password: vault.password,
          })
          .catch(() => null);
        if (res?.data?.session) {
          session = res.data.session;
          await updateAuthVaultSession(session);
        }
      }
    } else {
      await updateAuthVaultSession(session);
    }

    if (!session?.user?.id) {
      return BackgroundTask.BackgroundTaskResult.Success;
    }

    const userId = session.user.id;
    const email = session.user.email ?? '';

    const pendingBefore = await readPendingCompletions(userId);
    if (pendingBefore.length > 0) {
      const flushedIds: string[] = [];
      for (const item of pendingBefore) {
        try {
          await toggleDeadlineCompletionRemote(
            item.deadlineId,
            userId,
            item.completed
          );
          flushedIds.push(item.deadlineId);
        } catch {
          // Will retry on next background or foreground sync
        }
      }
      if (flushedIds.length > 0) {
        await removePendingCompletions(userId, flushedIds);
      }
    }

    const [prevState, prevUiCache, remainingPending, offlineAssetIds] =
      await Promise.all([
        readPersistedSyncState(),
        readCachedAppState(userId),
        readPendingCompletions(userId),
        getCachedAssetIds().catch(() => EMPTY_OFFLINE_SET),
      ]);
    const canCompareDiff = Boolean(prevState && prevState.userId === userId);
    if (
      !options?.force &&
      !emitDiffAlerts &&
      canCompareDiff &&
      remainingPending.length === 0 &&
      Date.now() - (prevState?.lastSyncedAt ?? 0) < 120_000
    ) {
      return BackgroundTask.BackgroundTaskResult.Success;
    }

    const loadedProfile = await fetchUserProfile(userId, email);
    const [rawDeadlines, loadedAssets, loadedSubjects, latestUpdate, loadedPopups] =
      await Promise.all([
        fetchDeadlinesForUser(userId),
        fetchAssetsRemote(offlineAssetIds),
        fetchSubjectsRemote(),
        fetchLatestAppUpdateRemote().catch(() => null),
        fetchAdminPopupsRemote({
          userId,
          roomId: loadedProfile.roomId,
          isAdmin: loadedProfile.role === 'admin',
        }).catch(() => []),
      ]);

    const now = Date.now();
    const loadedDeadlines = applyPendingCompletionsToDeadlines(
      filterActiveDeadlines(rawDeadlines, now),
      remainingPending
    );

    const role = loadedProfile.role;
    const roomId = loadedProfile.roomId;
    const courseAlerts = loadedProfile.courseAlerts;
    const reminderPrefs = await mergeWithDeviceSoundPrefs(
      loadedProfile.reminderPrefs
    );
    await cacheReminderPrefs(reminderPrefs);
    if (emitDiffAlerts && canCompareDiff && prevState) {
      for (const d of loadedDeadlines) {
        const inRoom = !d.roomId || role === 'admin' || d.roomId === roomId;
        const courseEnabled =
          d.courseCode === 'GEN' || courseAlerts[d.courseCode] !== false;
        if (!inRoom || !courseEnabled || d.completed || d.dueAt <= now) {
          continue;
        }

        const prevEntry = prevState.deadlines[d.id];
        if (!prevEntry) {
          await sendImmediatePhoneAlert({
            title: `New ${d.type}: ${d.courseCode}`,
            body: `"${d.title}" due ${formatDueShort(d.dueAt)} (${d.submissionMode}).`,
            dedupeKey: `${d.id}:${d.dueAt}:${d.title}`,
            data: { deadlineId: d.id },
            headless: true,
            reminderPrefs,
            quietCategory: 'deadline',
          });
        } else if (
          prevEntry.dueAt !== d.dueAt ||
          prevEntry.title !== d.title ||
          prevEntry.submissionMode !== d.submissionMode
        ) {
          await sendImmediatePhoneAlert({
            title: `Deadline Updated: ${d.courseCode}`,
            body: `"${d.title}" now due ${formatDueShort(d.dueAt)} (${d.submissionMode}).`,
            dedupeKey: `${d.id}:${d.dueAt}:${d.title}`,
            data: { deadlineId: d.id },
            headless: true,
            reminderPrefs,
            quietCategory: 'deadline',
          });
        }
      }

      if (reminderPrefs.instantAssetAlerts) {
        const prevAssetSet = new Set(prevState.assetIds);
        const newAssetItems = loadedAssets
          .slice(0, 40)
          .filter((a) => {
            if (prevAssetSet.has(a.id)) return false;
            const inRoom = !a.roomId || role === 'admin' || a.roomId === roomId;
            const code = a.courseCode || 'GEN';
            const courseEnabled = code === 'GEN' || courseAlerts[code] !== false;
            return inRoom && courseEnabled;
          })
          .map((a) => ({
            id: a.id,
            title: a.title,
            courseCode: a.courseCode || 'GEN',
            category: a.category,
          }));
        if (newAssetItems.length > 0) {
          await sendBatchedAssetUploadAlert({
            items: newAssetItems,
            reminderPrefs,
            headless: true,
          });
        }
      }

      if (Array.isArray(prevState.popupIds)) {
        const prevPopupSet = new Set(prevState.popupIds);
        for (const p of loadedPopups) {
          if (prevPopupSet.has(p.id)) continue;
          const matchesTarget =
            p.targetUserId === userId ||
            (!p.targetUserId && (!p.targetRoomId || p.targetRoomId === roomId));
          if (!matchesTarget) continue;
          await sendAdminPopupPhoneAlert(p, true);
        }
      }

      if (
        latestUpdate &&
        prevState.latestUpdateId !== latestUpdate.id &&
        isRemoteUpdateNewer(latestUpdate.versionLabel)
      ) {
        await sendAppUpdatePhoneAlert(latestUpdate, true);
      }
    }

    await syncUpcomingDeadlineAlerts({
      deadlines: loadedDeadlines,
      reminderPrefs,
      courseAlerts,
      headless: true,
    });
    await cancelMorningDigestAlerts();

    await Promise.all([
      persistBackgroundSyncSnapshot({
        userId,
        roomId,
        role,
        courseAlerts,
        reminderPrefs,
        deadlines: loadedDeadlines,
        assets: loadedAssets,
        latestUpdateId: latestUpdate?.id ?? prevState?.latestUpdateId ?? null,
        popupIds: loadedPopups.slice(0, 40).map((p) => p.id),
      }),
      writeCachedAppState(userId, {
        userId,
        profile: loadedProfile,
        role,
        courseAlerts,
        reminderPrefs,
        deadlines: loadedDeadlines,
        assets: loadedAssets,
        subjects: loadedSubjects,
        rooms: prevUiCache?.rooms ?? [],
        participants: prevUiCache?.participants ?? [],
        roomMembers: prevUiCache?.roomMembers ?? [],
        latestPatchUpdate: latestUpdate,
        savedAt: now,
      }),
    ]);

    return BackgroundTask.BackgroundTaskResult.Success;
  } catch {
    return BackgroundTask.BackgroundTaskResult.Failed;
  }
}

if (Platform.OS !== 'web') {
  if (!TaskManager.isTaskDefined(BACKGROUND_SYNC_TASK)) {
    TaskManager.defineTask(BACKGROUND_SYNC_TASK, async () => {
      return runBackgroundDeadlineSync({ emitDiffAlerts: true });
    });
  }

  if (!TaskManager.isTaskDefined(BACKGROUND_NOTIFICATION_TASK)) {
    TaskManager.defineTask(BACKGROUND_NOTIFICATION_TASK, async ({ data }) => {
      try {
        const rawPayload = data as
          | {
              data?: Record<string, unknown>;
              notification?: { data?: Record<string, unknown> };
            }
          | undefined;
        const remoteData =
          rawPayload?.data ?? rawPayload?.notification?.data ?? null;
        const dedupeKey = deriveRemotePushDedupeKey(remoteData);
        if (dedupeKey) {
          await markAlertKeyDelivered(dedupeKey);
        }
        const res = await runBackgroundDeadlineSync({ emitDiffAlerts: false });
        return res === BackgroundTask.BackgroundTaskResult.Success
          ? Notifications.BackgroundNotificationTaskResult.NewData
          : Notifications.BackgroundNotificationTaskResult.Failed;
      } catch {
        return Notifications.BackgroundNotificationTaskResult.Failed;
      }
    });
  }
}

export async function registerBackgroundSyncAsync(): Promise<boolean> {
  if (Platform.OS === 'web') return false;

  let backgroundTaskReady = false;
  try {
    const status = await BackgroundTask.getStatusAsync();
    if (status === BackgroundTask.BackgroundTaskStatus.Available) {
      const alreadyRegistered =
        await TaskManager.isTaskRegisteredAsync(BACKGROUND_SYNC_TASK);
      if (!alreadyRegistered) {
        await BackgroundTask.registerTaskAsync(BACKGROUND_SYNC_TASK, {
          minimumInterval: MIN_INTERVAL_MINUTES,
        });
      }
      backgroundTaskReady = true;
    }
  } catch {
    // Ignore on restricted OEMs
  }

  try {
    const notifRegistered = await TaskManager.isTaskRegisteredAsync(
      BACKGROUND_NOTIFICATION_TASK
    );
    if (!notifRegistered) {
      await Notifications.registerTaskAsync(BACKGROUND_NOTIFICATION_TASK);
    }
  } catch {
    // Remote notification background task registration is best-effort
  }

  return backgroundTaskReady;
}

export async function unregisterBackgroundSyncAsync(): Promise<void> {
  if (Platform.OS === 'web') return;
  try {
    if (await TaskManager.isTaskRegisteredAsync(BACKGROUND_SYNC_TASK)) {
      await BackgroundTask.unregisterTaskAsync(BACKGROUND_SYNC_TASK);
    }
  } catch {
    // ignore cleanup failures
  }
  try {
    if (await TaskManager.isTaskRegisteredAsync(BACKGROUND_NOTIFICATION_TASK)) {
      await Notifications.unregisterTaskAsync(BACKGROUND_NOTIFICATION_TASK);
    }
  } catch {
    // ignore cleanup failures
  }
}
