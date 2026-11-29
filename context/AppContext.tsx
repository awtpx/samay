import AsyncStorage from '@react-native-async-storage/async-storage';
import type { Session } from '@supabase/supabase-js';
import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import * as ExpoLinking from 'expo-linking';
import * as Notifications from 'expo-notifications';
import * as Updates from 'expo-updates';
import { AppState, Platform } from 'react-native';
import {
  AdminPopupMessage,
  AdminPopupSeverity,
  AppPatchUpdate,
  AssetCategory,
  AssetItem,
  ClassRoom,
  CourseInfo,
  DeadlineItem,
  FileType,
  RoomMember,
  RoomParticipant,
  STUDENT_PROFILE,
  SubjectName,
  UserRole,
} from '@/constants/mockData';
import {
  adminUpdateUserDetailsRemote,
  assignParticipantRoomRemote,
  createAdminPopupRemote,
  createAssetRemote,
  createDeadlineRemote,
  createRoomRemote,
  createSubjectRemote,
  deleteAdminPopupRemote,
  deleteAppUpdateRemote,
  deleteAssetRemote,
  deleteDeadlineRemote,
  deleteRoomRemote,
  deleteSubjectRemote,
  deleteUserAccountRemote,
  fetchAdminPopupsRemote,
  fetchAppUpdatesRemote,
  fetchAssetsRemote,
  fetchDeadlinesForUser,
  fetchLatestAppUpdateRemote,
  fetchRoomMembersRemote,
  fetchRoomParticipantsRemote,
  fetchRoomPresenceRemote,
  fetchRoomsRemote,
  fetchSubjectsRemote,
  fetchUserProfile,
  mapAppPopupRow,
  parseFallbackPopupRow,
  pruneExpiredDeadlinesRemote,
  publishAppUpdateRemote,
  toggleDeadlineCompletionRemote,
  touchMemberPresenceKeepalive,
  touchMemberPresenceRemote,
  updateAssetRemote,
  updateDeadlineRemote,
  updateParticipantRoleRemote,
  updateProfileField,
  updateRoomCodeRemote,
  updateSubjectRemote,
  upsertDevicePushTokenRemote,
  UserProfileRecord,
  verifySecretRoomCodeRemote,
} from '@/lib/academicService';
import {
  addDismissedPopupId,
  applyPendingCompletionsToDeadlines,
  clearAuthVaultRecord,
  clearCachedAppState,
  getDismissedPopupIds,
  getReliabilityPromptSnoozedUntil,
  readAuthVaultRecord,
  readCachedAppState,
  readLastActiveUserId,
  readPendingCompletions,
  removePendingCompletions,
  setDismissedUpdateId,
  setReliabilityPromptSnoozedUntil,
  updateAuthVaultSession,
  upsertPendingCompletion,
  writeAuthVaultRecord,
  writeCachedAppState,
  writeLastActiveUserId,
  clearLastActiveUserId,
} from '@/lib/appCache';
import {
  canInstallUnknownApps,
  downloadAndInstallApk,
  installDownloadedApkFile,
  isDirectApkDownloadUrl,
  isInAppApkInstallerSupported,
  openInstallUnknownAppsSettings,
} from '@/lib/apkUpdater';
import {
  getActiveOtaPatchLabel,
  getInstalledAppDisplayVersion,
  getInstalledAppVersion,
  isPopupVersionLabel,
  isRemoteUpdateNewer,
} from '@/lib/appVersion';
import {
  clearBackgroundSyncState,
  persistBackgroundSyncSnapshot,
  registerBackgroundSyncAsync,
  unregisterBackgroundSyncAsync,
} from '@/lib/backgroundSync';
import {
  getCachedAssetIds,
  removeCachedAssetFile,
} from '@/lib/offlineAssets';
import { resolveNotificationTapAction } from '@/lib/notificationRouting';
import {
  cacheReminderPrefs,
  cancelMorningDigestAlerts,
  checkReliabilityPermissions,
  ensureAndroidChannel,
  getActiveNotificationChannelId,
  getSupportedDevicePushTokens,
  initializePhoneNotifications,
  mergeWithDeviceSoundPrefs,
  openAndroidBackgroundWhitelistSettings,
  openAutoStartSettings,
  previewNotificationSound,
  ReliabilityPermissionStatus,
  requestExactAlarmPermission,
  requestPhoneNotificationPermission,
  requestUnrestrictedBatteryPermission,
  saveDeviceSoundPrefs,
  sendAdminPopupPhoneAlert,
  sendAppUpdatePhoneAlert,
  sendBatchedAssetUploadAlert,
  sendImmediatePhoneAlert,
  syncUpcomingDeadlineAlerts,
} from '@/lib/notifications';
import {
  applyDownloadedOtaPatch,
  checkForRemoteOtaAvailability,
  fetchLiveOtaServerStatus,
  fetchRemoteOtaPackage,
  isOtaSupported,
} from '@/lib/otaUpdates';
import {
  isSupabaseConfigured,
  supabase,
  supabasePublishableKey,
  supabaseUrl,
} from '@/lib/supabase';
import {
  DEFAULT_REMINDER_PREFS,
  extractErrorInfo,
  isAuthNetworkFailure,
  isCredentialRejectedError,
  isDeviceOnline,
  isNetworkError,
  isSchemaMissingError,
  normalizeReminderPrefs,
  PickedFilePayload,
  probeSupabaseReachable,
  ReminderPrefs,
  resolveCourseCodeFallback,
} from '@/lib/network';
import {
  AppFontPresetId,
  AppFontSet,
  AppThemeTokens,
  buildThemeTokens,
  CustomThemePalette,
  CustomThemesMap,
  getFontSet,
  isValidFontPresetId,
  ThemeMode,
} from '@/theme/tokens';
import {
  triggerErrorHaptic,
  triggerImpactHaptic,
  triggerSelectionHaptic,
  triggerSuccessHaptic,
} from '@/utils/haptics';
import { filterActiveDeadlines } from '@/utils/time';

export type { PickedFilePayload, ReminderPrefs } from '@/lib/network';

export interface AppPopupItem {
  id: string;
  variant: 'error' | 'success';
  title: string;
  message: string;
  code?: string;
}

export interface AppToastItem {
  id: string;
  variant: 'success' | 'error';
  message: string;
}

export interface NewDeadlineInput {
  title: string;
  subject: SubjectName;
  type: DeadlineItem['type'];
  dueAt?: number;
  hoursFromNow?: number;
  description: string;
  submissionMode: string;
  roomId?: string | null;
}

export interface NewAssetInput {
  title: string;
  subject: SubjectName;
  category: AssetCategory;
  fileType: FileType;
  sizeLabel: string;
  summary: string;
  pickedFile?: PickedFilePayload;
  roomId?: string | null;
}

export type SyncStatus = 'local' | 'syncing' | 'synced' | 'error';
export type OtaUpdateStage =
  | 'idle'
  | 'checking'
  | 'downloading'
  | 'installing'
  | 'applying'
  | 'ready'
  | 'up_to_date'
  | 'error';

interface AppContextValue {
  themeMode: ThemeMode;
  setThemeMode: (mode: ThemeMode) => void;
  tokens: AppThemeTokens;
  toggleTheme: () => void;
  fontPreset: AppFontPresetId;
  fonts: AppFontSet;
  setFontPreset: (preset: AppFontPresetId) => void;
  isOnline: boolean;
  customThemes: CustomThemesMap;
  saveCustomTheme: (
    mode: ThemeMode,
    palette: CustomThemePalette
  ) => Promise<void>;
  resetCustomTheme: (mode: ThemeMode) => Promise<void>;
  role: UserRole;
  canPublish: boolean;
  setRole: (role: UserRole) => void;
  searchQuery: string;
  setSearchQuery: (q: string) => void;
  isSearchOpen: boolean;
  toggleSearch: () => void;
  closeSearch: () => void;
  deadlines: DeadlineItem[];
  toggleDeadlineComplete: (id: string) => void;
  addDeadline: (input: NewDeadlineInput) => Promise<{ error?: string }>;
  updateDeadline: (
    id: string,
    input: NewDeadlineInput
  ) => Promise<{ error?: string }>;
  deleteDeadline: (id: string) => Promise<{ error?: string }>;
  assets: AssetItem[];
  addAsset: (input: NewAssetInput) => Promise<{ error?: string }>;
  addAssetsBatch: (
    inputs: NewAssetInput[]
  ) => Promise<{ error?: string; count: number }>;
  updateAsset: (
    id: string,
    input: NewAssetInput
  ) => Promise<{ error?: string }>;
  deleteAsset: (id: string) => Promise<{ error?: string }>;
  markAssetOfflineCached: (id: string) => void;
  courseAlerts: Record<string, boolean>;
  toggleCourseAlert: (courseCode: string) => void;
  setAllCourseAlerts: (enabled: boolean) => void;
  reminderPrefs: Required<ReminderPrefs>;
  toggleReminderPref: (key: keyof ReminderPrefs) => void;
  updateReminderPrefs: (patch: Partial<ReminderPrefs>) => void;
  scheduledAlertCount: number;
  backgroundSyncActive: boolean;
  pendingCompletionCount: number;
  installedAppVersion: string;
  installedAppDisplayVersion: string;
  installedOtaPatchLabel: string | null;
  pendingApkUpdate: AppPatchUpdate | null;
  apkUpdateTarget: AppPatchUpdate | null;
  apkNeedsPermission: boolean;
  startApkUpdateInstall: (update: AppPatchUpdate) => Promise<void>;
  installReadyApkNow: () => Promise<void>;
  openApkInstallPermissionSettings: () => Promise<void>;
  sendTestPhoneAlert: () => Promise<void>;
  openBatteryWhitelistSettings: () => Promise<void>;
  reliabilityStatus: ReliabilityPermissionStatus | null;
  reliabilityPromptVisible: boolean;
  checkingReliability: boolean;
  pushTokenRegistered: boolean;
  otaPatchReady: boolean;
  checkingOtaPatch: boolean;
  otaStage: OtaUpdateStage;
  otaProgress: number;
  otaError: string | null;
  otaTargetVersion: string | null;
  shouldShowUpdateScreen: boolean;
  isOtaPreviewMode: boolean;
  dismissUpdateScreen: () => void;
  checkForOtaPatch: (manual?: boolean) => Promise<void>;
  applyOtaPatchNow: () => Promise<void>;
  dismissOtaPatch: () => void;
  openReliabilityPrompt: () => Promise<void>;
  refreshReliabilityStatus: (
    autoOpenIfNeeded?: boolean
  ) => Promise<ReliabilityPermissionStatus | null>;
  requestBatteryAndAutoStartPermission: (
    target?: 'next' | 'notifications' | 'battery' | 'exact-alarm' | 'autostart'
  ) => Promise<void>;
  dismissReliabilityPrompt: (snoozeHours?: number) => void;
  isCreateSheetOpen: boolean;
  createTab: 'deadline' | 'asset' | 'notice';
  setCreateTab: (tab: 'deadline' | 'asset' | 'notice') => void;
  openCreateSheet: (initialTab?: 'deadline' | 'asset' | 'notice') => void;
  closeCreateSheet: () => void;
  previewAsset: AssetItem | null;
  openPreviewAsset: (asset: AssetItem) => void;
  closePreviewAsset: () => void;
  // Auth & Supabase Live Sync
  isAuthenticated: boolean;
  session: Session | null;
  authReady: boolean;
  profile: UserProfileRecord;
  syncStatus: SyncStatus;
  syncMessage: string | null;
  activePopup: AppPopupItem | null;
  popupQueueCount: number;
  showErrorPopup: (title: string, message?: string, code?: string) => void;
  showSuccessPopup: (title: string, message?: string, tag?: string) => void;
  dismissPopup: (clearAll?: boolean) => void;
  activeToast: AppToastItem | null;
  showToast: (message: string, variant?: 'success' | 'error') => void;
  dismissToast: () => void;
  signInWithEmail: (
    email: string,
    password: string,
    options?: { silent?: boolean }
  ) => Promise<{ error?: string }>;
  resetPasswordForEmail: (email: string) => Promise<{ error?: string }>;
  signUpWithEmail: (
    input: {
      email: string;
      password: string;
      fullName: string;
      rollNumber: string;
      roomCode: string;
    },
    options?: { silent?: boolean }
  ) => Promise<{ error?: string; needsEmailConfirm?: boolean }>;
  signOut: () => Promise<void>;
  refreshRemoteData: () => Promise<void>;
  // Secret Room & Admin Management
  rooms: ClassRoom[];
  subjects: CourseInfo[];
  classSubjects: CourseInfo[];
  participants: RoomParticipant[];
  roomMembers: RoomMember[];
  roomMembersUnavailable: boolean;
  onlineMemberIds: Record<string, true>;
  memberLastSeenMap: Record<string, string>;
  refreshRoomMembers: () => Promise<void>;
  verifyRoomCode: (code: string) => Promise<ClassRoom | null>;
  createRoom: (input: {
    roomName: string;
    semesterBadge: string;
    secretCode: string;
  }) => Promise<{ error?: string }>;
  updateRoomCode: (
    roomId: string,
    nextSecretCode: string,
    nextRoomName?: string
  ) => Promise<{ error?: string }>;
  deleteRoom: (roomId: string) => Promise<{ error?: string }>;
  addSubject: (input: {
    subject: string;
    code: string;
    shortLabel: string;
    instructor: string;
    roomId?: string;
  }) => Promise<{ error?: string }>;
  updateSubject: (
    subjectIdOrCode: string,
    input: {
      subject: string;
      code: string;
      shortLabel: string;
      instructor: string;
    }
  ) => Promise<{ error?: string }>;
  deleteSubject: (subjectIdOrCode: string) => Promise<{ error?: string }>;
  updateParticipantRole: (
    participantId: string,
    nextRole: UserRole
  ) => Promise<{ error?: string }>;
  assignParticipantRoom: (
    participantId: string,
    roomId: string
  ) => Promise<{ error?: string }>;
  updateParticipantDetails: (
    participantId: string,
    input: {
      fullName: string;
      rollNumber: string;
      email: string;
      password?: string;
      roomId?: string;
      role?: UserRole;
    }
  ) => Promise<{ error?: string }>;
  removeParticipant: (participantId: string) => Promise<{ error?: string }>;
  appUpdates: AppPatchUpdate[];
  activePatchUpdate: AppPatchUpdate | null;
  dismissPatchUpdate: (persistDismissal?: boolean) => void;
  openPatchUpdate: (update: AppPatchUpdate) => void;
  publishAppUpdate: (input: {
    versionLabel: string;
    title: string;
    message: string;
    downloadUrl: string;
  }) => Promise<{ error?: string }>;
  deleteAppUpdate: (updateId: string) => Promise<{ error?: string }>;
  adminPopups: AdminPopupMessage[];
  activeAdminPopup: AdminPopupMessage | null;
  dismissAdminPopup: (persistDismissal?: boolean) => void;
  previewAdminPopup: (popup: AdminPopupMessage) => void;
  publishAdminPopup: (input: {
    title: string;
    message: string;
    severity: AdminPopupSeverity;
    targetRoomId?: string;
    targetUserId?: string;
    actionLabel?: string;
    actionUrl?: string;
    imageUrl?: string;
    pickedImage?: PickedFilePayload;
  }) => Promise<{ error?: string }>;
  deleteAdminPopup: (
    popupId: string,
    source?: 'popups' | 'updates_fallback',
    imageStoragePath?: string
  ) => Promise<{ error?: string }>;
}

const DEFAULT_PROFILE: UserProfileRecord = {
  id: 'default-profile',
  fullName: STUDENT_PROFILE.name,
  rollNumber: STUDENT_PROFILE.rollNumber,
  program: STUDENT_PROFILE.program,
  semesterBadge: STUDENT_PROFILE.semesterBadge,
  batch: STUDENT_PROFILE.batch,
  email: STUDENT_PROFILE.email,
  role: 'student',
  roomId: undefined,
  roomName: undefined,
  roomCode: undefined,
  cgpa: STUDENT_PROFILE.cgpa,
  courseAlerts: {},
  reminderPrefs: DEFAULT_REMINDER_PREFS,
};

const EMPTY_OFFLINE_SET = new Set<string>();
const THEME_MODE_STORAGE_KEY = 'samay_theme_mode_v1';
const CUSTOM_THEMES_STORAGE_KEY = 'samay_custom_themes_v1';
const FONT_PRESET_STORAGE_KEY = 'samay_font_preset_v1';

function mergeLastSeenRecords(
  prev: Record<string, string>,
  incoming: Record<string, string | undefined>
): Record<string, string> {
  let changed = false;
  const next = { ...prev };
  for (const [uid, rawTs] of Object.entries(incoming)) {
    if (!uid || !rawTs) continue;
    const incomingMs = Date.parse(rawTs);
    if (!Number.isFinite(incomingMs)) continue;
    const prevMs = next[uid] ? Date.parse(next[uid]) : 0;
    if (!Number.isFinite(prevMs) || incomingMs > prevMs) {
      next[uid] = rawTs;
      changed = true;
    }
  }
  return changed ? next : prev;
}

export interface ThemeSliceValue {
  themeMode: ThemeMode;
  tokens: AppThemeTokens;
  fontPreset: AppFontPresetId;
  fonts: AppFontSet;
  customThemes: CustomThemesMap;
}

export interface UiOverlaySliceValue {
  activeToast: AppToastItem | null;
  dismissToast: () => void;
  searchQuery: string;
  isSearchOpen: boolean;
  isCreateSheetOpen: boolean;
  createTab: 'deadline' | 'asset' | 'notice';
  previewAsset: AssetItem | null;
}

const ThemeSliceContext = createContext<ThemeSliceValue | undefined>(undefined);
const NetworkSliceContext = createContext<boolean | undefined>(undefined);
const UiOverlaySliceContext = createContext<UiOverlaySliceValue | undefined>(
  undefined
);
const AppContext = createContext<AppContextValue | undefined>(undefined);

export function AppProvider({ children }: { children: React.ReactNode }) {
  const [themeMode, setThemeModeState] = useState<ThemeMode>('dark');
  const [fontPreset, setFontPresetState] = useState<AppFontPresetId>('default');
  const [customThemes, setCustomThemes] = useState<CustomThemesMap>({});
  const [isOnline, setIsOnline] = useState<boolean>(() => isDeviceOnline());
  const [role, setRoleState] = useState<UserRole>('student');
  const [searchQuery, setSearchQuery] = useState('');
  const [isSearchOpen, setIsSearchOpen] = useState(false);

  const [deadlines, setDeadlines] = useState<DeadlineItem[]>([]);
  const [assets, setAssets] = useState<AssetItem[]>([]);
  const [rooms, setRooms] = useState<ClassRoom[]>([]);
  const [subjects, setSubjects] = useState<CourseInfo[]>([]);
  const [participants, setParticipants] = useState<RoomParticipant[]>([]);
  const [roomMembers, setRoomMembers] = useState<RoomMember[]>([]);
  const [roomMembersUnavailable, setRoomMembersUnavailable] = useState(false);
  const [onlineMemberIds, setOnlineMemberIds] = useState<Record<string, true>>({});
  const [memberLastSeenMap, setMemberLastSeenMap] = useState<Record<string, string>>({});

  const [courseAlerts, setCourseAlerts] = useState<Record<string, boolean>>({});
  const [reminderPrefs, setReminderPrefs] = useState<Required<ReminderPrefs>>(
    DEFAULT_REMINDER_PREFS
  );
  const [activeToast, setActiveToast] = useState<AppToastItem | null>(null);
  const toastTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const [isCreateSheetOpen, setIsCreateSheetOpen] = useState(false);
  const [createTab, setCreateTab] = useState<'deadline' | 'asset' | 'notice'>('deadline');
  const [previewAssetId, setPreviewAssetId] = useState<string | null>(null);

  const [isAuthenticated, setIsAuthenticated] = useState(false);
  const [authReady, setAuthReady] = useState(false);
  const [session, setSession] = useState<Session | null>(null);
  const [profile, setProfile] = useState<UserProfileRecord>(DEFAULT_PROFILE);
  const [syncStatus, setSyncStatus] = useState<SyncStatus>('local');
  const [syncMessage, setSyncMessage] = useState<string | null>(null);
  const [popupQueue, setPopupQueue] = useState<AppPopupItem[]>([]);
  const [scheduledAlertCount, setScheduledAlertCount] = useState(0);
  const [backgroundSyncActive, setBackgroundSyncActive] = useState(false);
  const [pendingCompletionCount, setPendingCompletionCount] = useState(0);
  const [appUpdates, setAppUpdates] = useState<AppPatchUpdate[]>([]);
  const [activePatchUpdate, setActivePatchUpdate] =
    useState<AppPatchUpdate | null>(null);
  const [pendingApkUpdate, setPendingApkUpdate] =
    useState<AppPatchUpdate | null>(null);
  const [apkUpdateTarget, setApkUpdateTarget] =
    useState<AppPatchUpdate | null>(null);
  const [apkDownloadedFilePath, setApkDownloadedFilePath] = useState<
    string | null
  >(null);
  const [apkNeedsPermission, setApkNeedsPermission] = useState(false);
  const [adminPopups, setAdminPopups] = useState<AdminPopupMessage[]>([]);
  const [activeAdminPopup, setActiveAdminPopup] =
    useState<AdminPopupMessage | null>(null);
  const [reliabilityStatus, setReliabilityStatus] =
    useState<ReliabilityPermissionStatus | null>(null);
  const [reliabilityPromptVisible, setReliabilityPromptVisible] =
    useState(false);
  const [checkingReliability, setCheckingReliability] = useState(false);
  const [pushTokenRegistered, setPushTokenRegistered] = useState(false);
  const [otaPatchReady, setOtaPatchReady] = useState(false);
  const [checkingOtaPatch, setCheckingOtaPatch] = useState(false);
  const [otaStage, setOtaStage] = useState<OtaUpdateStage>('idle');
  const [otaProgress, setOtaProgress] = useState(0);
  const [otaError, setOtaError] = useState<string | null>(null);
  const [otaTargetVersion, setOtaTargetVersion] = useState<string | null>(null);
  const [shouldShowUpdateScreen, setShouldShowUpdateScreen] = useState(false);
  const [isOtaPreviewMode, setIsOtaPreviewMode] = useState(false);

  const updatesHook = Updates.useUpdates();
  const otaInFlightRef = useRef(false);
  const otaPreviewTimersRef = useRef<ReturnType<typeof setTimeout>[]>([]);
  const lastEntryCheckedKeyRef = useRef<string | null>(null);
  const didStartupOtaCheckRef = useRef(false);
  const pendingApkPermissionFileRef = useRef<string | null>(null);
  const apkInstallInFlightRef = useRef(false);

  const deadlineSnapshotRef = useRef<
    Map<string, { title: string; dueAt: number }>
  >(new Map());
  const hasLoadedDeadlinesRef = useRef(false);
  const popupSnapshotRef = useRef<Set<string>>(new Set());
  const hasLoadedPopupsRef = useRef(false);
  const latestUpdateIdRef = useRef<string | null>(null);
  const lastSyncedPushKeyRef = useRef<string | null>(null);
  const hasAutoPromptedReliabilityRef = useRef(false);
  const lastOtaCheckAtRef = useRef(0);
  const hasHydratedCacheRef = useRef(false);
  const recoveringSessionRef = useRef(false);
  const explicitSignOutRef = useRef(false);
  const bootstrappedRef = useRef(false);
  const lastSyncAtRef = useRef(0);
  const isOnlineRef = useRef(isOnline);
  const syncInFlightRef = useRef<Promise<{ error?: string; code?: string } | undefined> | null>(null);
  const sessionRef = useRef<Session | null>(session);
  const sessionUserId = session?.user?.id ?? null;
  const registeredBgUserRef = useRef<string | null>(null);
  const lastAlertSyncKeyRef = useRef<string>('');
  useEffect(() => {
    sessionRef.current = session;
  }, [session]);

  useEffect(() => {
    isOnlineRef.current = isOnline;
  }, [isOnline]);
  const alertFilterRef = useRef({
    courseAlerts,
    reminderPrefs,
    roomId: profile.roomId,
    role,
    userId: session?.user?.id,
  });
  alertFilterRef.current = {
    courseAlerts,
    reminderPrefs,
    roomId: profile.roomId,
    role,
    userId: session?.user?.id,
  };

  const mountedRef = useRef(true);
  useEffect(() => {
    mountedRef.current = true;
    return () => {
      mountedRef.current = false;
    };
  }, []);

  const tokens = useMemo(
    () => buildThemeTokens(themeMode, customThemes[themeMode]),
    [customThemes, themeMode]
  );

  const fonts = useMemo(() => getFontSet(fontPreset), [fontPreset]);

  useEffect(() => {
    if (Platform.OS === 'web' && typeof window !== 'undefined') {
      const updateWebOnline = () => {
        setIsOnline(typeof navigator !== 'undefined' ? navigator.onLine !== false : true);
      };
      updateWebOnline();
      window.addEventListener('online', updateWebOnline);
      window.addEventListener('offline', updateWebOnline);
      return () => {
        window.removeEventListener('online', updateWebOnline);
        window.removeEventListener('offline', updateWebOnline);
      };
    }

    let cancelled = false;
    const probeConnectivity = async () => {
      if (!isDeviceOnline()) {
        if (!cancelled) setIsOnline(false);
        return;
      }
      if (!isSupabaseConfigured) {
        if (!cancelled) setIsOnline(true);
        return;
      }
      const reachable = await probeSupabaseReachable(
        supabaseUrl,
        supabasePublishableKey,
        3000
      );
      if (!cancelled) {
        setIsOnline(reachable);
      }
    };

    let timer: ReturnType<typeof setTimeout> | null = null;
    const scheduleNextProbe = () => {
      if (cancelled) return;
      const delayMs = isOnlineRef.current ? 45_000 : 15_000;
      timer = setTimeout(async () => {
        if (cancelled) return;
        if (AppState.currentState === 'active') {
          await probeConnectivity();
        }
        scheduleNextProbe();
      }, delayMs);
    };

    void probeConnectivity().finally(() => {
      scheduleNextProbe();
    });
    const sub = AppState.addEventListener('change', (nextState) => {
      if (nextState === 'active') {
        void probeConnectivity();
      }
    });

    return () => {
      cancelled = true;
      if (timer) clearTimeout(timer);
      sub.remove();
    };
  }, []);

  useEffect(() => {
    let active = true;
    (async () => {
      try {
        const [savedMode, savedCustomJson, savedFontPreset] = await Promise.all([
          AsyncStorage.getItem(THEME_MODE_STORAGE_KEY),
          AsyncStorage.getItem(CUSTOM_THEMES_STORAGE_KEY),
          AsyncStorage.getItem(FONT_PRESET_STORAGE_KEY),
        ]);
        if (!active) return;
        if (savedMode === 'light' || savedMode === 'dark') {
          setThemeModeState(savedMode);
        }
        if (isValidFontPresetId(savedFontPreset)) {
          setFontPresetState(savedFontPreset);
        }
        if (savedCustomJson) {
          const parsed = JSON.parse(savedCustomJson) as CustomThemesMap;
          if (parsed && typeof parsed === 'object') {
            setCustomThemes(parsed);
          }
        }
      } catch {
        // Non-fatal local storage fallback
      }
    })();
    return () => {
      active = false;
    };
  }, []);

  const enqueuePopup = useCallback(
    (
      variant: 'error' | 'success',
      titleOrMessage: string,
      maybeMessage?: string,
      code?: string
    ) => {
      const hasExplicitMessage =
        typeof maybeMessage === 'string' && maybeMessage.trim().length > 0;
      const fallbackTitle = variant === 'success' ? 'Updated' : 'Error';
      const fallbackBody =
        variant === 'success'
          ? 'Updated successfully.'
          : 'An unexpected error occurred.';
      const title = hasExplicitMessage ? titleOrMessage.trim() : fallbackTitle;
      const message = hasExplicitMessage
        ? maybeMessage.trim()
        : titleOrMessage.trim() || fallbackBody;

      if (variant === 'success') {
        triggerSuccessHaptic();
      } else {
        triggerErrorHaptic();
      }

      setPopupQueue((prev) => {
        const last = prev[prev.length - 1];
        if (
          last &&
          last.variant === variant &&
          last.title === title &&
          last.message === message
        ) {
          return prev;
        }
        return [
          ...prev,
          {
            id: `${variant}-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
            variant,
            title,
            message,
            code,
          },
        ];
      });
    },
    []
  );

  const showErrorPopup = useCallback(
    (titleOrMessage: string, maybeMessage?: string, code?: string) => {
      enqueuePopup('error', titleOrMessage, maybeMessage, code);
    },
    [enqueuePopup]
  );

  const showSuccessPopup = useCallback(
    (titleOrMessage: string, maybeMessage?: string, tag?: string) => {
      enqueuePopup('success', titleOrMessage, maybeMessage, tag);
    },
    [enqueuePopup]
  );

  const dismissPopup = useCallback((clearAll = false) => {
    triggerSelectionHaptic();
    setPopupQueue((prev) => (clearAll ? [] : prev.slice(1)));
  }, []);

  const dismissToast = useCallback(() => {
    if (toastTimerRef.current) {
      clearTimeout(toastTimerRef.current);
      toastTimerRef.current = null;
    }
    setActiveToast(null);
  }, []);

  const showToast = useCallback(
    (message: string, variant: 'success' | 'error' = 'success') => {
      if (toastTimerRef.current) {
        clearTimeout(toastTimerRef.current);
      }
      setActiveToast({
        id: `toast-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
        variant,
        message,
      });
      toastTimerRef.current = setTimeout(() => {
        setActiveToast(null);
        toastTimerRef.current = null;
      }, 2800);
    },
    []
  );

  useEffect(() => {
    return () => {
      if (toastTimerRef.current) {
        clearTimeout(toastTimerRef.current);
      }
    };
  }, []);

  const reportActionError = useCallback(
    (
      title: string,
      errOrMsg: unknown,
      fallbackMessage: string,
      silent = false
    ): { error: string } => {
      const extracted = extractErrorInfo(errOrMsg, fallbackMessage);
      const lower = extracted.message.toLowerCase();
      const message =
        lower.includes('rate limit') ||
        extracted.code === 'over_email_send_rate_limit'
          ? 'Too many email requests right now. Please wait a few minutes and try again.'
          : extracted.message;
      if (!silent) {
        showErrorPopup(title, message, extracted.code);
      }
      return { error: message };
    },
    [showErrorPopup]
  );

  const requireSupabaseOnlineSession = useCallback(
    (title: string): Session | { error: string } => {
      if (!isSupabaseConfigured) {
        return reportActionError(
          title,
          'Cloud sync service is temporarily unavailable.',
          'Cloud sync unavailable.'
        );
      }
      if (!isDeviceOnline()) {
        return reportActionError(
          title,
          'Internet connection is required to save changes.',
          'No internet connection.'
        );
      }
      if (!session) {
        return reportActionError(
          title,
          isAuthenticated
            ? 'Reconnecting your session. Please try again in a moment.'
            : 'Active session required. Please sign in again.',
          isAuthenticated ? 'Reconnecting session.' : 'Sign in required.'
        );
      }
      return session;
    },
    [isAuthenticated, reportActionError, session]
  );

  const clearSessionData = useCallback(() => {
    setDeadlines([]);
    setAssets([]);
    setRooms([]);
    setSubjects([]);
    setParticipants([]);
    setRoomMembers([]);
    setRoomMembersUnavailable(false);
    setOnlineMemberIds({});
    setMemberLastSeenMap({});
    setCourseAlerts({});
    setReminderPrefs(DEFAULT_PROFILE.reminderPrefs);
    setProfile(DEFAULT_PROFILE);
    setRoleState('student');
    setPreviewAssetId(null);
    setScheduledAlertCount(0);
    setBackgroundSyncActive(false);
    setPendingCompletionCount(0);
    setAppUpdates([]);
    setActivePatchUpdate(null);
    setAdminPopups([]);
    setActiveAdminPopup(null);
    latestUpdateIdRef.current = null;
    lastSyncedPushKeyRef.current = null;
    hasAutoPromptedReliabilityRef.current = false;
    setReliabilityPromptVisible(false);
    setPushTokenRegistered(false);
    hasLoadedDeadlinesRef.current = false;
    deadlineSnapshotRef.current.clear();
    hasLoadedPopupsRef.current = false;
    popupSnapshotRef.current.clear();
    hasHydratedCacheRef.current = false;
  }, []);

  const applyMemberPresence = useCallback(
    (
      members: RoomMember[],
      extraPresence?: Record<string, string>
    ): RoomMember[] => {
      const incoming: Record<string, string | undefined> = {
        ...(extraPresence ?? {}),
      };
      for (const m of members) {
        if (m.lastSeenAt) {
          const existingMs = incoming[m.id] ? Date.parse(incoming[m.id]!) : 0;
          const memberMs = Date.parse(m.lastSeenAt);
          if (
            Number.isFinite(memberMs) &&
            (!Number.isFinite(existingMs) || memberMs > existingMs)
          ) {
            incoming[m.id] = m.lastSeenAt;
          }
        }
      }
      if (Object.keys(incoming).length > 0 && mountedRef.current) {
        setMemberLastSeenMap((prev) => mergeLastSeenRecords(prev, incoming));
      }
      return members.map((m) => {
        const ts = incoming[m.id];
        return ts && ts !== m.lastSeenAt ? { ...m, lastSeenAt: ts } : m;
      });
    },
    []
  );

  const accessTokenRef = useRef<string | undefined>(undefined);
  accessTokenRef.current = session?.access_token;
  const reminderPrefsRef = useRef<Required<ReminderPrefs>>(DEFAULT_REMINDER_PREFS);
  reminderPrefsRef.current = reminderPrefs;

  const syncPushTokensForSession = useCallback(
    async (userId: string, roomId?: string, prefsOverride?: ReminderPrefs) => {
      if (Platform.OS === 'web' || !isSupabaseConfigured || !isDeviceOnline()) {
        return;
      }
      try {
        const tokens = await getSupportedDevicePushTokens();
        if (!tokens.expoPushToken && !tokens.devicePushToken) return;
        const activePrefs = prefsOverride ?? reminderPrefsRef.current;
        const channelId = getActiveNotificationChannelId(
          activePrefs.notificationSound,
          activePrefs.customSoundUri
        );
        const appVersionWithChannel = `${tokens.appVersion}|${channelId}`;
        const pushKey = `${userId}:${roomId ?? 'none'}:${tokens.expoPushToken ?? ''}:${tokens.devicePushToken ?? ''}:${appVersionWithChannel}`;
        if (lastSyncedPushKeyRef.current === pushKey) {
          if (mountedRef.current) setPushTokenRegistered(true);
          return;
        }
        await upsertDevicePushTokenRemote({
          userId,
          roomId,
          expoPushToken: tokens.expoPushToken,
          devicePushToken: tokens.devicePushToken,
          platform: Platform.OS,
          appVersion: appVersionWithChannel,
        });
        lastSyncedPushKeyRef.current = pushKey;
        if (mountedRef.current) setPushTokenRegistered(true);
      } catch {
        // Ignore gracefully when Firebase or network is unavailable
      }
    },
    []
  );

  const flushPendingCompletions = useCallback(
    async (userId: string): Promise<number> => {
      if (!isSupabaseConfigured || !isDeviceOnline()) return 0;
      const pending = await readPendingCompletions(userId);
      if (mountedRef.current) setPendingCompletionCount(pending.length);
      if (pending.length === 0) return 0;

      const syncedIds: string[] = [];
      for (const item of pending) {
        try {
          await toggleDeadlineCompletionRemote(
            item.deadlineId,
            userId,
            item.completed
          );
          syncedIds.push(item.deadlineId);
        } catch (err) {
          if (!isNetworkError(err)) {
            syncedIds.push(item.deadlineId);
          }
        }
      }

      if (syncedIds.length > 0) {
        const remaining = await removePendingCompletions(userId, syncedIds);
        if (mountedRef.current) setPendingCompletionCount(remaining.length);
      }
      return syncedIds.length;
    },
    []
  );

  const hydrateFromCache = useCallback(async (userId: string): Promise<boolean> => {
    const [cached, pending, offlineIds] = await Promise.all([
      readCachedAppState(userId),
      readPendingCompletions(userId),
      getCachedAssetIds().catch(() => EMPTY_OFFLINE_SET),
    ]);
    if (mountedRef.current) setPendingCompletionCount(pending.length);
    if (!cached || !mountedRef.current) return false;

    const activeDeadlines = applyPendingCompletionsToDeadlines(
      filterActiveDeadlines(cached.deadlines, Date.now()),
      pending
    );
    const mergedReminderPrefs = await mergeWithDeviceSoundPrefs(
      cached.reminderPrefs
    );
    if (!mountedRef.current) return false;

    setProfile(cached.profile);
    setRoleState(cached.role);
    setCourseAlerts(cached.courseAlerts);
    setReminderPrefs(mergedReminderPrefs);
    setDeadlines(activeDeadlines);
    setAssets(
      cached.assets.map((a) =>
        offlineIds.has(a.id) && !a.offlineCached
          ? { ...a, offlineCached: true }
          : a
      )
    );
    setSubjects(cached.subjects);
    if (Array.isArray(cached.roomMembers)) {
      setRoomMembers(cached.roomMembers);
      const cachedPresence: Record<string, string | undefined> = {};
      for (const m of cached.roomMembers) {
        if (m.lastSeenAt) cachedPresence[m.id] = m.lastSeenAt;
      }
      if (Object.keys(cachedPresence).length > 0) {
        setMemberLastSeenMap((prev) => mergeLastSeenRecords(prev, cachedPresence));
      }
    }
    if (cached.role === 'admin') {
      setRooms(cached.rooms);
      setParticipants(cached.participants);
    }

    const snap = new Map<string, { title: string; dueAt: number }>();
    for (const d of activeDeadlines) {
      snap.set(d.id, { title: d.title, dueAt: d.dueAt });
    }
    deadlineSnapshotRef.current = snap;
    hasLoadedDeadlinesRef.current = true;
    hasHydratedCacheRef.current = true;

    if (cached.latestPatchUpdate) {
      latestUpdateIdRef.current = cached.latestPatchUpdate.id;
      if (isRemoteUpdateNewer(cached.latestPatchUpdate.versionLabel)) {
        setPendingApkUpdate(cached.latestPatchUpdate);
        setApkUpdateTarget(cached.latestPatchUpdate);
        setOtaTargetVersion(cached.latestPatchUpdate.versionLabel);
        setShouldShowUpdateScreen(true);
        setActivePatchUpdate(null);
      } else {
        setPendingApkUpdate(null);
        setApkUpdateTarget(null);
        setShouldShowUpdateScreen(false);
        setActivePatchUpdate(null);
      }
    }
    return true;
  }, []);

  const syncFromSupabase = useCallback(
    (
      activeSession: Session | null
    ): Promise<{ error?: string; code?: string } | undefined> => {
      if (syncInFlightRef.current) {
        return syncInFlightRef.current;
      }

      const runSync = async (): Promise<
        { error?: string; code?: string } | undefined
      > => {
        if (!isSupabaseConfigured) {
          const msg = 'Cloud sync service is unavailable.';
          setSyncStatus('error');
          setSyncMessage(msg);
          return { error: msg, code: 'SYNC_UNAVAILABLE' };
        }

        if (!activeSession) {
          clearSessionData();
          setSyncStatus('local');
          setSyncMessage('Sign in to sync');
          return;
        }

        if (!isDeviceOnline()) {
          const msg = hasHydratedCacheRef.current
            ? 'Offline — showing saved data.'
            : 'No internet connection. Connect to sync.';
          setSyncStatus('error');
          setSyncMessage(msg);
          return { error: msg, code: 'OFFLINE' };
        }

        setSyncStatus('syncing');
        setSyncMessage(null);
        try {
        const userId = activeSession.user.id;
        const email = activeSession.user.email ?? '';

        await flushPendingCompletions(userId).catch(() => 0);

        const loadedProfile = await fetchUserProfile(userId, email);
        const cachedOfflineIds = await getCachedAssetIds().catch(
          () => EMPTY_OFFLINE_SET
        );
        const [
          rawDeadlines,
          loadedAssets,
          loadedSubjects,
          latestUpdate,
          loadedPopups,
          remainingPending,
        ] = await Promise.all([
          fetchDeadlinesForUser(userId),
          fetchAssetsRemote(cachedOfflineIds),
          fetchSubjectsRemote(),
          fetchLatestAppUpdateRemote().catch(() => null),
          fetchAdminPopupsRemote({
            userId,
            roomId: loadedProfile.roomId,
            isAdmin: loadedProfile.role === 'admin',
          }).catch(() => []),
          readPendingCompletions(userId),
        ]);

        const loadedDeadlines = applyPendingCompletionsToDeadlines(
          filterActiveDeadlines(rawDeadlines, Date.now()),
          remainingPending
        );
        if (loadedProfile.role === 'admin') {
          void pruneExpiredDeadlinesRemote();
        }

        if (!mountedRef.current) return;

        const roomSubjectsForAlerts =
          loadedProfile.role === 'admin'
            ? loadedSubjects
            : loadedSubjects.filter(
                (s) => !s.roomId || !loadedProfile.roomId || s.roomId === loadedProfile.roomId
              );
        const mergedAlerts: Record<string, boolean> = {
          ...loadedProfile.courseAlerts,
        };
        let missingAlertKey = false;
        for (const subj of roomSubjectsForAlerts) {
          if (mergedAlerts[subj.code] === undefined) {
            mergedAlerts[subj.code] = true;
            missingAlertKey = true;
          }
        }
        if (missingAlertKey) {
          updateProfileField(userId, { course_alerts: mergedAlerts }).catch(() => {});
        }

        const effectiveReminderPrefs = await mergeWithDeviceSoundPrefs(
          loadedProfile.reminderPrefs
        );
        if (!mountedRef.current || explicitSignOutRef.current || !sessionRef.current) return;

        setProfile({ ...loadedProfile, reminderPrefs: effectiveReminderPrefs });
        setRoleState(loadedProfile.role);
        setCourseAlerts(mergedAlerts);
        setReminderPrefs(effectiveReminderPrefs);
        setDeadlines(loadedDeadlines);
        setAssets(loadedAssets);
        setSubjects(loadedSubjects);

        if (hasLoadedDeadlinesRef.current) {
          for (const d of loadedDeadlines) {
            const prev = deadlineSnapshotRef.current.get(d.id);
            const courseEnabled =
              d.courseCode === 'GEN' || mergedAlerts[d.courseCode] !== false;
            if (!courseEnabled || d.completed || d.dueAt <= Date.now()) {
              continue;
            }
            if (!prev) {
              sendImmediatePhoneAlert({
                title: `New Deadline: ${d.courseCode}`,
                body: `"${d.title}" (${d.type}) added — submit via ${d.submissionMode}.`,
                dedupeKey: `${d.id}:${d.dueAt}:${d.title}`,
                data: { deadlineId: d.id },
              }).catch(() => {});
            } else if (prev.dueAt !== d.dueAt || prev.title !== d.title) {
              sendImmediatePhoneAlert({
                title: `Deadline Updated: ${d.courseCode}`,
                body: `"${d.title}" schedule or details were updated.`,
                dedupeKey: `${d.id}:${d.dueAt}:${d.title}`,
                data: { deadlineId: d.id },
              }).catch(() => {});
            }
          }
        }
        const nextSnapshot = new Map<string, { title: string; dueAt: number }>();
        for (const d of loadedDeadlines) {
          nextSnapshot.set(d.id, { title: d.title, dueAt: d.dueAt });
        }
        deadlineSnapshotRef.current = nextSnapshot;
        hasLoadedDeadlinesRef.current = true;

        const validLatestUpdate =
          latestUpdate &&
          !isPopupVersionLabel(latestUpdate.versionLabel) &&
          !latestUpdate.downloadUrl.trim().startsWith('none://')
            ? latestUpdate
            : null;

        if (validLatestUpdate) {
          const isNewerThanInstalled = isRemoteUpdateNewer(
            validLatestUpdate.versionLabel
          );
          if (
            isNewerThanInstalled &&
            latestUpdateIdRef.current &&
            latestUpdateIdRef.current !== validLatestUpdate.id
          ) {
            sendAppUpdatePhoneAlert(validLatestUpdate).catch(() => {});
          }
          latestUpdateIdRef.current = validLatestUpdate.id;
          if (isNewerThanInstalled) {
            if (mountedRef.current) {
              setPendingApkUpdate(validLatestUpdate);
              setApkUpdateTarget(validLatestUpdate);
              setOtaTargetVersion(validLatestUpdate.versionLabel);
              setOtaStage((prev) =>
                prev === 'downloading' || prev === 'installing' || prev === 'ready'
                  ? prev
                  : 'up_to_date'
              );
              setActivePatchUpdate(null);
              setShouldShowUpdateScreen(true);
            }
          } else if (mountedRef.current) {
            setPendingApkUpdate(null);
            setActivePatchUpdate(null);
          }
        } else if (mountedRef.current) {
          setPendingApkUpdate(null);
          setActivePatchUpdate(null);
        }

        if (mountedRef.current) {
          setAdminPopups(loadedPopups);
          const dismissedPopups = await getDismissedPopupIds(userId);

          if (hasLoadedPopupsRef.current) {
            for (const p of loadedPopups) {
              if (popupSnapshotRef.current.has(p.id) || dismissedPopups.has(p.id)) {
                continue;
              }
              const matchesUser =
                p.targetUserId === userId ||
                (!p.targetUserId &&
                  (!p.targetRoomId || p.targetRoomId === loadedProfile.roomId) &&
                  loadedProfile.role !== 'admin');
              if (matchesUser) {
                sendAdminPopupPhoneAlert(p).catch(() => {});
              }
            }
          }
          popupSnapshotRef.current = new Set(loadedPopups.map((p) => p.id));
          hasLoadedPopupsRef.current = true;

          const candidatePopup = loadedPopups.find(
            (p) =>
              !dismissedPopups.has(p.id) &&
              (loadedProfile.role !== 'admin' ||
                p.targetUserId === userId ||
                p.targetRoomId === loadedProfile.roomId)
          );
          if (mountedRef.current) {
            setActiveAdminPopup(candidatePopup ?? null);
          }
        }

        persistBackgroundSyncSnapshot({
          userId,
          roomId: loadedProfile.roomId,
          role: loadedProfile.role,
          courseAlerts: mergedAlerts,
          reminderPrefs: effectiveReminderPrefs,
          deadlines: loadedDeadlines,
          assets: loadedAssets,
          latestUpdateId: validLatestUpdate?.id ?? null,
          popupIds: loadedPopups.slice(0, 40).map((p) => p.id),
        }).catch(() => {});

        if (Platform.OS !== 'web') {
          void syncPushTokensForSession(userId, loadedProfile.roomId);
        }

        let nextRooms: ClassRoom[] = [];
        let nextParticipants: RoomParticipant[] = [];
        let nextRoomMembers: RoomMember[] = [];
        const selfFallbackMember: RoomMember = {
          id: loadedProfile.id,
          fullName: loadedProfile.fullName,
          rollNumber: loadedProfile.rollNumber,
          role: loadedProfile.role,
          roomId: loadedProfile.roomId ?? '',
          roomCode: loadedProfile.roomCode,
          semesterBadge: loadedProfile.semesterBadge,
          batch: loadedProfile.batch,
          program: loadedProfile.program,
        };

        const filterToAssignedRoom = (list: RoomMember[]) =>
          loadedProfile.roomId
            ? list.filter((m) => m.roomId === loadedProfile.roomId)
            : [];

        if (loadedProfile.role === 'admin') {
          const [
            loadedRooms,
            loadedParticipants,
            loadedUpdates,
            membersResult,
            presenceMap,
          ] = await Promise.all([
            fetchRoomsRemote(),
            fetchRoomParticipantsRemote(),
            fetchAppUpdatesRemote().catch(() => []),
            loadedProfile.roomId
              ? fetchRoomMembersRemote(loadedProfile.roomId).catch(() => null)
              : Promise.resolve({ members: [] as RoomMember[], rpcUnavailable: false }),
            loadedProfile.roomId
              ? fetchRoomPresenceRemote(loadedProfile.roomId)
              : Promise.resolve({} as Record<string, string>),
          ]);
          if (!mountedRef.current || explicitSignOutRef.current || !sessionRef.current) return;
          nextRooms = loadedRooms;
          nextParticipants = loadedParticipants;
          setRooms(loadedRooms);
          setParticipants(loadedParticipants);
          setAppUpdates(loadedUpdates);

          if (!loadedProfile.roomId) {
            nextRoomMembers = [];
            setRoomMembers([]);
            setRoomMembersUnavailable(false);
          } else if (membersResult && !membersResult.rpcUnavailable) {
            nextRoomMembers = applyMemberPresence(
              filterToAssignedRoom(membersResult.members),
              presenceMap
            );
            setRoomMembers(nextRoomMembers);
            setRoomMembersUnavailable(false);
          } else {
            const roomLookup = new Map(loadedRooms.map((r) => [r.id, r]));
            nextRoomMembers = applyMemberPresence(
              loadedParticipants
                .filter((p) => p.roomId === loadedProfile.roomId)
                .map((p) => {
                  const matchedRoom = p.roomId ? roomLookup.get(p.roomId) : undefined;
                  return {
                    id: p.id,
                    fullName: p.fullName,
                    rollNumber: p.rollNumber,
                    role: p.role,
                    roomId: p.roomId,
                    roomName: matchedRoom?.roomName,
                    roomCode: matchedRoom?.secretCode,
                    semesterBadge: matchedRoom?.semesterBadge,
                  };
                }),
              presenceMap
            );
            setRoomMembers(nextRoomMembers);
            setRoomMembersUnavailable(false);
          }
        } else {
          setRooms([]);
          setParticipants([]);
          setAppUpdates(latestUpdate ? [latestUpdate] : []);

          if (!loadedProfile.roomId) {
            nextRoomMembers = [];
            setRoomMembers([]);
            setRoomMembersUnavailable(false);
          } else {
            const [membersResult, presenceMap] = await Promise.all([
              fetchRoomMembersRemote(loadedProfile.roomId).catch(() => null),
              fetchRoomPresenceRemote(loadedProfile.roomId),
            ]);
            if (!mountedRef.current || explicitSignOutRef.current || !sessionRef.current) return;
            if (membersResult && !membersResult.rpcUnavailable) {
              nextRoomMembers = applyMemberPresence(
                filterToAssignedRoom(membersResult.members),
                presenceMap
              );
              setRoomMembers(nextRoomMembers);
              setRoomMembersUnavailable(false);
            } else if (membersResult?.rpcUnavailable) {
              nextRoomMembers = applyMemberPresence(
                [selfFallbackMember],
                presenceMap
              );
              setRoomMembers(nextRoomMembers);
              setRoomMembersUnavailable(true);
            }
          }
        }

        let resolvedProfile = loadedProfile;
        if (loadedProfile.roomId) {
          const matchedRoom = nextRooms.find(
            (r) => r.id === loadedProfile.roomId
          );
          const matchedMember = nextRoomMembers.find(
            (m) =>
              m.roomId === loadedProfile.roomId &&
              (m.roomName || m.roomCode || m.semesterBadge)
          );
          const nextRoomName =
            matchedRoom?.roomName ??
            matchedMember?.roomName ??
            loadedProfile.roomName;
          const nextRoomCode =
            matchedRoom?.secretCode ??
            matchedMember?.roomCode ??
            loadedProfile.roomCode;
          const nextSemesterBadge =
            matchedRoom?.semesterBadge ??
            matchedMember?.semesterBadge ??
            loadedProfile.semesterBadge;
          if (
            nextRoomName !== loadedProfile.roomName ||
            nextRoomCode !== loadedProfile.roomCode ||
            nextSemesterBadge !== loadedProfile.semesterBadge
          ) {
            resolvedProfile = {
              ...loadedProfile,
              roomName: nextRoomName,
              roomCode: nextRoomCode,
              semesterBadge: nextSemesterBadge,
            };
            setProfile(resolvedProfile);
          }
        }

        if (!mountedRef.current || explicitSignOutRef.current || !sessionRef.current) return;

        writeCachedAppState(userId, {
          userId,
          profile: { ...resolvedProfile, reminderPrefs: effectiveReminderPrefs },
          role: resolvedProfile.role,
          courseAlerts: mergedAlerts,
          reminderPrefs: effectiveReminderPrefs,
          deadlines: loadedDeadlines,
          assets: loadedAssets,
          subjects: loadedSubjects,
          rooms: nextRooms,
          participants: nextParticipants,
          roomMembers: nextRoomMembers,
          latestPatchUpdate: latestUpdate,
          savedAt: Date.now(),
        }).catch(() => {});

        hasHydratedCacheRef.current = true;
        lastSyncAtRef.current = Date.now();
        isOnlineRef.current = true;
        setIsOnline(true);
        setSyncStatus('synced');
        setSyncMessage(null);
        return undefined;
      } catch (err: unknown) {
        if (!mountedRef.current) return;
        if (isNetworkError(err)) {
          setIsOnline(false);
          const msg = 'Offline — showing saved data.';
          setSyncStatus('error');
          setSyncMessage(msg);
          return { error: msg, code: 'OFFLINE' };
        }
        const { message, code } = extractErrorInfo(
          err,
          'Unable to sync right now. Please try again.'
        );
        setSyncStatus('error');
        setSyncMessage(message);
        return { error: message, code };
      }
      };

      const promise = runSync().finally(() => {
        if (syncInFlightRef.current === promise) {
          syncInFlightRef.current = null;
        }
      });
      syncInFlightRef.current = promise;
      return promise;
    },
    [applyMemberPresence, clearSessionData, flushPendingCompletions, syncPushTokensForSession]
  );

  const restoreSupabaseSessionFromVault = useCallback(async (): Promise<{
    session: Session | null;
    invalidCredentials?: boolean;
    error?: string;
  }> => {
    let lastErrorMessage: string | undefined;
    try {
      const { data, error } = await supabase.auth.getSession();
      if (data.session) {
        await updateAuthVaultSession(data.session);
        return { session: data.session };
      }
      if (error) {
        lastErrorMessage = error.message;
      }
    } catch (err) {
      if (err instanceof Error) lastErrorMessage = err.message;
    }

    const vault = await readAuthVaultRecord();
    if (!vault) {
      return { session: null, error: lastErrorMessage };
    }

    // Attempt token restoration from App Data vault if Supabase storage dropped it
    if (vault.accessToken && vault.refreshToken) {
      try {
        const { data, error } = await supabase.auth.setSession({
          access_token: vault.accessToken,
          refresh_token: vault.refreshToken,
        });
        if (data.session) {
          await updateAuthVaultSession(data.session);
          return { session: data.session };
        }
        if (error) lastErrorMessage = error.message;
      } catch (err) {
        if (err instanceof Error) lastErrorMessage = err.message;
      }
    }

    // Silent background re-auth from saved App Data credentials when refresh token rotated/expired across networks
    if (vault.email && vault.password && isDeviceOnline()) {
      try {
        const { data: loginData, error: loginErr } =
          await supabase.auth.signInWithPassword({
            email: vault.email,
            password: vault.password,
          });
        if (loginData.session) {
          await updateAuthVaultSession(loginData.session);
          return { session: loginData.session };
        }
        if (loginErr && isCredentialRejectedError(loginErr)) {
          await clearAuthVaultRecord().catch(() => {});
          return {
            session: null,
            invalidCredentials: true,
            error: loginErr.message,
          };
        }
        if (loginErr) lastErrorMessage = loginErr.message;
      } catch (err) {
        if (isCredentialRejectedError(err)) {
          await clearAuthVaultRecord().catch(() => {});
          return {
            session: null,
            invalidCredentials: true,
            error: err instanceof Error ? err.message : 'Invalid credentials.',
          };
        }
        if (err instanceof Error) lastErrorMessage = err.message;
      }
    }

    return { session: null, error: lastErrorMessage };
  }, []);

  const recoverSessionAndSync = useCallback(async (): Promise<{
    error?: string;
    code?: string;
  } | undefined> => {
    if (!isSupabaseConfigured) {
      return { error: 'Cloud sync service is unavailable.', code: 'SYNC_UNAVAILABLE' };
    }
    if (!isDeviceOnline()) {
      const msg = hasHydratedCacheRef.current
        ? 'Offline — showing saved data.'
        : 'No internet connection. Connect to sync.';
      setSyncStatus('error');
      setSyncMessage(msg);
      return { error: msg, code: 'OFFLINE' };
    }
    const activeSession = sessionRef.current;
    if (activeSession) {
      return syncFromSupabase(activeSession);
    }
    if (recoveringSessionRef.current) return undefined;

    recoveringSessionRef.current = true;
    try {
      const restored = await restoreSupabaseSessionFromVault();
      if (!mountedRef.current) return undefined;
      if (restored.session) {
        sessionRef.current = restored.session;
        setSession(restored.session);
        setIsAuthenticated(true);
        await writeLastActiveUserId(restored.session.user.id);
        return await syncFromSupabase(restored.session);
      }
      if (restored.invalidCredentials) {
        setIsAuthenticated(false);
        clearSessionData();
        clearLastActiveUserId().catch(() => {});
        setSyncStatus('local');
        setSyncMessage('Sign in to sync');
        return { error: restored.error || 'Please sign in again.' };
      }
      const msg = 'Offline — showing saved data.';
      setSyncStatus('error');
      setSyncMessage(msg);
      return { error: msg, code: 'OFFLINE' };
    } catch (err) {
      if (!mountedRef.current) return undefined;
      if (isAuthNetworkFailure(err)) {
        const msg = 'Offline — showing saved data.';
        setSyncStatus('error');
        setSyncMessage(msg);
        return { error: msg, code: 'OFFLINE' };
      }
      return { error: 'Unable to verify session.' };
    } finally {
      recoveringSessionRef.current = false;
    }
  }, [clearSessionData, restoreSupabaseSessionFromVault, syncFromSupabase]);

  // Startup: hydrate local cache immediately from App Data for offline access, then silently verify/restore Supabase session
  useEffect(() => {
    let mounted = true;
    if (Platform.OS !== 'web') {
      supabase.auth.startAutoRefresh();
    }

    async function bootstrap() {
      if (bootstrappedRef.current) return;
      bootstrappedRef.current = true;
      if (!isSupabaseConfigured) {
        if (!mounted) return;
        setSyncStatus('error');
        setSyncMessage('Cloud sync service is unavailable.');
        setAuthReady(true);
        return;
      }

      let hydratedUserId: string | null = null;
      let hasAppDataAuth = false;
      try {
        const [lastUserId, vault] = await Promise.all([
          readLastActiveUserId(),
          readAuthVaultRecord(),
        ]);
        const targetUid = lastUserId || vault?.userId || null;
        if (targetUid && mounted) {
          hasAppDataAuth = true;
          const didHydrate = await hydrateFromCache(targetUid);
          if (mounted) {
            if (didHydrate) {
              hydratedUserId = targetUid;
            } else if (vault) {
              setProfile((prev) => ({
                ...prev,
                id: vault.userId,
                email: vault.email || prev.email,
              }));
            }
            setIsAuthenticated(true);
            setSyncStatus(isDeviceOnline() ? 'syncing' : 'error');
            setSyncMessage(
              isDeviceOnline() ? null : 'Offline — showing saved data.'
            );
            setAuthReady(true);
          }
        }
      } catch {
        // Ignore cache hydration failures and continue to live session check
      }

      try {
        const restored = await restoreSupabaseSessionFromVault();
        if (!mounted) return;
        if (restored.session) {
          setSession(restored.session);
          setIsAuthenticated(true);
          await writeLastActiveUserId(restored.session.user.id);
          if (hydratedUserId !== restored.session.user.id) {
            await hydrateFromCache(restored.session.user.id);
          }
          void syncFromSupabase(restored.session);
        } else if (restored.invalidCredentials) {
          setIsAuthenticated(false);
          clearSessionData();
          clearLastActiveUserId().catch(() => {});
          setSyncStatus('local');
          setSyncMessage('Sign in to sync');
        } else if (hasAppDataAuth) {
          // Keep user logged in seamlessly using saved app data across offline / network switches
          setIsAuthenticated(true);
          setSyncStatus('error');
          setSyncMessage('Offline — showing saved data.');
        } else {
          setSyncStatus('local');
          setSyncMessage('Sign in to sync');
        }
      } catch (err) {
        if (!mounted) return;
        if (hasAppDataAuth || isAuthNetworkFailure(err)) {
          if (hasAppDataAuth) setIsAuthenticated(true);
          setSyncStatus('error');
          setSyncMessage('Offline — showing saved data.');
        } else {
          const { message } = extractErrorInfo(
            err,
            'Failed to initialize user session.'
          );
          setSyncStatus('error');
          setSyncMessage(message);
        }
      } finally {
        if (mounted) {
          setAuthReady(true);
        }
      }
    }

    bootstrap();

    if (!isSupabaseConfigured) {
      return () => {
        mounted = false;
        if (Platform.OS !== 'web') {
          supabase.auth.stopAutoRefresh();
        }
      };
    }

    const { data: listener } = supabase.auth.onAuthStateChange(
      (event, nextSession) => {
        if (!mounted || event === 'INITIAL_SESSION') return;

        if (nextSession) {
          const sameUserRefresh =
            event === 'TOKEN_REFRESHED' &&
            sessionRef.current?.user?.id === nextSession.user.id;
          sessionRef.current = nextSession;
          void updateAuthVaultSession(nextSession);
          if (sameUserRefresh) {
            return;
          }
          setSession(nextSession);
          setIsAuthenticated(true);
          void writeLastActiveUserId(nextSession.user.id);
          void syncFromSupabase(nextSession);
        } else if (event === 'SIGNED_OUT') {
          if (explicitSignOutRef.current) {
            explicitSignOutRef.current = false;
            setSession(null);
            setIsAuthenticated(false);
            clearSessionData();
            clearLastActiveUserId().catch(() => {});
            setSyncStatus('local');
            setSyncMessage('Sign in to sync');
          } else {
            // Transient token expiry / network handoff: keep user logged in on App Data and recover silently
            setSession(null);
            void recoverSessionAndSync();
          }
        }
      }
    );

    return () => {
      mounted = false;
      listener.subscription.unsubscribe();
      if (Platform.OS !== 'web') {
        supabase.auth.stopAutoRefresh();
      }
    };
  }, [clearSessionData, hydrateFromCache, recoverSessionAndSync, restoreSupabaseSessionFromVault, syncFromSupabase]);

  // Auto-sync when Web regains internet while logged in (including offline-cached sessions)
  useEffect(() => {
    if (Platform.OS !== 'web' || typeof window === 'undefined') return;
    const handleOnline = () => {
      if ((session || isAuthenticated) && isSupabaseConfigured) {
        void recoverSessionAndSync();
      }
    };
    window.addEventListener('online', handleOnline);
    return () => {
      window.removeEventListener('online', handleOnline);
    };
  }, [isAuthenticated, recoverSessionAndSync, session]);

  // Auto-recover session & sync once connectivity or foreground resumes (piggybacks on consolidated probe)
  useEffect(() => {
    if (!isAuthenticated || !isSupabaseConfigured) return;
    const needsRecoveryOrSync =
      !session || syncStatus === 'error' || syncStatus === 'local';
    if (!needsRecoveryOrSync) return;

    if (isOnline && (Platform.OS === 'web' || AppState.currentState === 'active')) {
      void recoverSessionAndSync();
    }

    let appStateSub: { remove: () => void } | null = null;
    if (Platform.OS !== 'web') {
      appStateSub = AppState.addEventListener('change', (nextState) => {
        if (nextState === 'active') {
          supabase.auth.startAutoRefresh();
          if (isOnlineRef.current) {
            void recoverSessionAndSync();
          }
        } else {
          supabase.auth.stopAutoRefresh();
        }
      });
    }

    return () => {
      appStateSub?.remove();
    };
  }, [isAuthenticated, isOnline, recoverSessionAndSync, session, syncStatus]);

  // Realtime listener for live cross-device Supabase changes
  useEffect(() => {
    if (!sessionUserId || !isSupabaseConfigured) return;

    let debounceTimer: ReturnType<typeof setTimeout> | null = null;
    let assetBatchTimer: ReturnType<typeof setTimeout> | null = null;
    let pendingRealtimeAssets: {
      id: string;
      title: string;
      courseCode: string;
      category?: string;
    }[] = [];

    const flushAssetBatchAlert = () => {
      assetBatchTimer = null;
      if (pendingRealtimeAssets.length === 0) return;
      const batch = [...pendingRealtimeAssets];
      pendingRealtimeAssets = [];
      const { reminderPrefs: activePrefs } = alertFilterRef.current;
      void sendBatchedAssetUploadAlert({
        items: batch,
        reminderPrefs: activePrefs,
      }).catch(() => {});
    };

    const scheduleRealtimeSync = () => {
      if (debounceTimer) clearTimeout(debounceTimer);
      debounceTimer = setTimeout(() => {
        if (isDeviceOnline() && sessionRef.current) {
          void syncFromSupabase(sessionRef.current);
        }
      }, 1200);
    };

    const channel = supabase
      .channel('academics-hub-realtime')
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'deadlines' },
        (payload) => {
          if (
            (payload.eventType === 'INSERT' || payload.eventType === 'UPDATE') &&
            payload.new
          ) {
            const row = payload.new as {
              id?: string;
              room_id?: string | null;
              title?: string;
              course_code?: string;
              task_type?: string;
              due_at?: string;
              submission_mode?: string;
            };
            const {
              courseAlerts: activeAlerts,
              roomId: myRoomId,
              role: myRole,
            } = alertFilterRef.current;
            const inMyRoom =
              !row.room_id || myRole === 'admin' || row.room_id === myRoomId;
            const courseCode = row.course_code || 'GEN';
            const courseEnabled =
              courseCode === 'GEN' || activeAlerts[courseCode] !== false;
            if (inMyRoom && courseEnabled && row.id && row.title) {
              const dueMs = row.due_at ? new Date(row.due_at).getTime() : 0;
              sendImmediatePhoneAlert({
                title:
                  payload.eventType === 'UPDATE'
                    ? `Deadline Updated: ${courseCode}`
                    : `New Deadline: ${courseCode}`,
                body: `"${row.title}" (${row.task_type || 'Task'}) — ${row.submission_mode || 'Check app'}.`,
                dedupeKey: `${row.id}:${dueMs}:${row.title}`,
                data: { deadlineId: row.id },
              }).catch(() => {});
            }
          }
          scheduleRealtimeSync();
        }
      )
      .on(
        'postgres_changes',
        {
          event: '*',
          schema: 'public',
          table: 'deadline_completions',
          filter: `user_id=eq.${sessionUserId}`,
        },
        scheduleRealtimeSync
      )
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'assets' },
        (payload) => {
          if (payload.eventType === 'INSERT' && payload.new) {
            const row = payload.new as {
              id?: string;
              room_id?: string | null;
              title?: string;
              course_code?: string;
              category?: string;
            };
            const {
              courseAlerts: activeAlerts,
              reminderPrefs: activePrefs,
              roomId: myRoomId,
              role: myRole,
            } = alertFilterRef.current;
            const inMyRoom =
              !row.room_id || myRole === 'admin' || row.room_id === myRoomId;
            const courseCode = row.course_code || 'GEN';
            const courseEnabled =
              courseCode === 'GEN' || activeAlerts[courseCode] !== false;
            if (
              activePrefs.instantAssetAlerts &&
              inMyRoom &&
              courseEnabled &&
              row.id &&
              row.title
            ) {
              if (!pendingRealtimeAssets.some((item) => item.id === row.id)) {
                pendingRealtimeAssets.push({
                  id: row.id,
                  title: row.title,
                  courseCode,
                  category: row.category,
                });
              }
              if (assetBatchTimer) clearTimeout(assetBatchTimer);
              assetBatchTimer = setTimeout(flushAssetBatchAlert, 6000);
            }
          }
          scheduleRealtimeSync();
        }
      )
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'room_subjects' },
        scheduleRealtimeSync
      )
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'class_rooms' },
        scheduleRealtimeSync
      )
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'profiles' },
        scheduleRealtimeSync
      )
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'app_popups' },
        (payload) => {
          if (payload.eventType === 'INSERT' && payload.new) {
            const row = payload.new as Record<string, any>;
            const mapped = mapAppPopupRow(row);
            const { roomId: myRoomId, role: myRole, userId: myUserId } =
              alertFilterRef.current;
            const targetedToMe =
              mapped.targetUserId === myUserId ||
              (!mapped.targetUserId &&
                (!mapped.targetRoomId || mapped.targetRoomId === myRoomId) &&
                myRole !== 'admin');
            if (targetedToMe && !popupSnapshotRef.current.has(mapped.id)) {
              popupSnapshotRef.current.add(mapped.id);
              sendAdminPopupPhoneAlert(mapped).catch(() => {});
            }
          }
          scheduleRealtimeSync();
        }
      )
      .on(
        'postgres_changes',
        { event: '*', schema: 'public', table: 'app_updates' },
        (payload) => {
          if (payload.eventType === 'INSERT' && payload.new) {
            const row = payload.new as Record<string, any>;
            const rawLabel = String(row.version_label ?? '');
            const rawUrl = String(row.download_url ?? '').trim();
            const isPopupFallback =
              isPopupVersionLabel(rawLabel) ||
              rawUrl.startsWith('none://') ||
              rawUrl.startsWith('{');

            if (isPopupFallback) {
              const parsedPopup = parseFallbackPopupRow(row);
              if (parsedPopup) {
                const { roomId: myRoomId, role: myRole, userId: myUserId } =
                  alertFilterRef.current;
                const targetedToMe =
                  parsedPopup.targetUserId === myUserId ||
                  (!parsedPopup.targetUserId &&
                    (!parsedPopup.targetRoomId ||
                      parsedPopup.targetRoomId === myRoomId) &&
                    myRole !== 'admin');
                if (
                  targetedToMe &&
                  !popupSnapshotRef.current.has(parsedPopup.id)
                ) {
                  popupSnapshotRef.current.add(parsedPopup.id);
                  sendAdminPopupPhoneAlert(parsedPopup).catch(() => {});
                }
              }
            } else {
              const nextUpdate: AppPatchUpdate = {
                id: row.id,
                versionLabel: rawLabel || 'v1.0.1',
                title: row.title ?? 'Patch Update Available',
                message: row.message ?? '',
                downloadUrl:
                  row.download_url ??
                  'https://github.com/awtpx/samay/releases/latest',
                createdAt: row.created_at ?? new Date().toISOString(),
              };
              latestUpdateIdRef.current = nextUpdate.id;
              if (isRemoteUpdateNewer(nextUpdate.versionLabel)) {
                setPendingApkUpdate(nextUpdate);
                setApkUpdateTarget(nextUpdate);
                setOtaTargetVersion(nextUpdate.versionLabel);
                setOtaStage((prev) =>
                  prev === 'downloading' || prev === 'installing' || prev === 'ready'
                    ? prev
                    : 'up_to_date'
                );
                setActivePatchUpdate(null);
                setShouldShowUpdateScreen(true);
                sendAppUpdatePhoneAlert(nextUpdate).catch(() => {});
              }
            }
          }
          scheduleRealtimeSync();
        }
      )
      .subscribe();

    return () => {
      if (debounceTimer) clearTimeout(debounceTimer);
      if (assetBatchTimer) clearTimeout(assetBatchTimer);
      supabase.removeChannel(channel);
    };
  }, [sessionUserId, syncFromSupabase]);

  // Room-scoped Realtime Presence (online indicator + instant & persistent last-seen updates)
  useEffect(() => {
    const userId = session?.user?.id;
    const roomId = profile.roomId;

    if (!userId || !roomId || !isSupabaseConfigured) {
      setOnlineMemberIds({});
      return;
    }

    let isCleaningUp = false;

    const presenceChannel = supabase.channel(`room-presence:${roomId}`, {
      config: {
        presence: {
          key: userId,
        },
      },
    });

    const syncPresenceState = () => {
      if (isCleaningUp || !mountedRef.current) return;
      const state = presenceChannel.presenceState<{
        user_id?: string;
        online_at?: string;
      }>();
      const nextOnline: Record<string, true> = {};
      for (const [key, presences] of Object.entries(state)) {
        if (Array.isArray(presences) && presences.length > 0) {
          nextOnline[key] = true;
        }
      }
      setOnlineMemberIds(nextOnline);
    };

    const trackSelf = () => {
      if (isCleaningUp || !isDeviceOnline()) return;
      void presenceChannel
        .track({
          user_id: userId,
          online_at: new Date().toISOString(),
        })
        .catch(() => {});
      void touchMemberPresenceRemote(roomId).then((ts) => {
        if (!ts || isCleaningUp || !mountedRef.current) return;
        setMemberLastSeenMap((prev) =>
          mergeLastSeenRecords(prev, { [userId]: ts })
        );
      });
    };

    presenceChannel
      .on('presence', { event: 'sync' }, syncPresenceState)
      .on('presence', { event: 'join' }, ({ key }) => {
        if (isCleaningUp || !mountedRef.current || !key) return;
        setOnlineMemberIds((prev) =>
          prev[key] ? prev : { ...prev, [key]: true }
        );
      })
      .on('presence', { event: 'leave' }, ({ key }) => {
        if (isCleaningUp || !mountedRef.current || !key) return;
        const state = presenceChannel.presenceState();
        const remaining = state[key];
        const stillOnline = Array.isArray(remaining) && remaining.length > 0;
        if (!stillOnline) {
          setOnlineMemberIds((prev) => {
            if (!prev[key]) return prev;
            const next = { ...prev };
            delete next[key];
            return next;
          });
          const leftAt = new Date().toISOString();
          setMemberLastSeenMap((prev) =>
            mergeLastSeenRecords(prev, { [key]: leftAt })
          );
        }
      })
      .on(
        'postgres_changes',
        {
          event: '*',
          schema: 'public',
          table: 'member_presence',
          filter: `room_id=eq.${roomId}`,
        },
        (payload) => {
          if (isCleaningUp || !mountedRef.current) return;
          const row = payload.new as
            | { user_id?: string; last_seen_at?: string }
            | undefined;
          if (row?.user_id && row?.last_seen_at) {
            const uid = row.user_id;
            const ts = row.last_seen_at;
            setMemberLastSeenMap((prev) =>
              mergeLastSeenRecords(prev, { [uid]: ts })
            );
          }
        }
      )
      .subscribe((status) => {
        if (isCleaningUp) return;
        if (status === 'SUBSCRIBED') {
          const isActive =
            Platform.OS === 'web'
              ? isDeviceOnline()
              : AppState.currentState === 'active' && isDeviceOnline();
          if (isActive) {
            trackSelf();
          }
        }
      });

    const heartbeatTimer = setInterval(() => {
      if (isCleaningUp || !isDeviceOnline()) return;
      if (Platform.OS !== 'web' && AppState.currentState !== 'active') return;
      void touchMemberPresenceRemote(roomId).then((ts) => {
        if (!ts || isCleaningUp || !mountedRef.current) return;
        setMemberLastSeenMap((prev) =>
          mergeLastSeenRecords(prev, { [userId]: ts })
        );
      });
    }, 60_000);

    let appStateSub: { remove: () => void } | null = null;
    if (Platform.OS !== 'web') {
      appStateSub = AppState.addEventListener('change', (nextState) => {
        if (isCleaningUp) return;
        if (nextState === 'active') {
          trackSelf();
        } else if (nextState === 'background') {
          void presenceChannel.untrack().catch(() => {});
          if (isDeviceOnline()) {
            void touchMemberPresenceRemote(roomId).then((ts) => {
              if (!ts || isCleaningUp || !mountedRef.current) return;
              setMemberLastSeenMap((prev) =>
                mergeLastSeenRecords(prev, { [userId]: ts })
              );
            });
          }
        }
      });
    }

    const handleWebOnline = () => trackSelf();
    const handleWebOffline = () => {
      void presenceChannel.untrack().catch(() => {});
    };
    const handleWebPageHide = () => {
      void presenceChannel.untrack().catch(() => {});
      touchMemberPresenceKeepalive(accessTokenRef.current, roomId);
    };

    if (Platform.OS === 'web' && typeof window !== 'undefined') {
      window.addEventListener('online', handleWebOnline);
      window.addEventListener('offline', handleWebOffline);
      window.addEventListener('pagehide', handleWebPageHide);
      window.addEventListener('beforeunload', handleWebPageHide);
    }

    return () => {
      isCleaningUp = true;
      clearInterval(heartbeatTimer);
      appStateSub?.remove();
      if (Platform.OS === 'web' && typeof window !== 'undefined') {
        window.removeEventListener('online', handleWebOnline);
        window.removeEventListener('offline', handleWebOffline);
        window.removeEventListener('pagehide', handleWebPageHide);
        window.removeEventListener('beforeunload', handleWebPageHide);
      }
      void presenceChannel.untrack().catch(() => {});
      void supabase.removeChannel(presenceChannel);
    };
  }, [profile.roomId, session?.user?.id]);

  // Handle tapping a phone notification (Announcements vs App Patch Updates)
  useEffect(() => {
    if (Platform.OS === 'web') return;

    const handleNotificationResponse = (
      response: Notifications.NotificationResponse | null
    ) => {
      const data = response?.notification?.request?.content?.data as
        | Record<string, unknown>
        | undefined;
      const action = resolveNotificationTapAction(data);
      if (action.type === 'admin-popup') {
        setActivePatchUpdate(null);
        setActiveAdminPopup(action.popup);
        return;
      }
      if (action.type === 'app-update') {
        setPendingApkUpdate(action.update);
        setApkUpdateTarget(action.update);
        setOtaTargetVersion(action.update.versionLabel);
        setShouldShowUpdateScreen(true);
        setActivePatchUpdate(null);
        return;
      }
    };

    Notifications.getLastNotificationResponseAsync()
      .then(handleNotificationResponse)
      .catch(() => {});

    const sub = Notifications.addNotificationResponseReceivedListener(
      handleNotificationResponse
    );
    return () => sub.remove();
  }, []);

  // Keep rotated native FCM device push tokens updated in Supabase
  useEffect(() => {
    if (!session || Platform.OS === 'web') return;
    const sub = Notifications.addPushTokenListener((token) => {
      if (typeof token?.data !== 'string' || !token.data.trim()) return;
      upsertDevicePushTokenRemote({
        userId: session.user.id,
        roomId: profile.roomId,
        devicePushToken: token.data.trim(),
        platform: Platform.OS,
        appVersion: getInstalledAppVersion(),
      })
        .then(() => {
          if (mountedRef.current) setPushTokenRegistered(true);
        })
        .catch(() => {});
    });
    return () => sub.remove();
  }, [profile.roomId, session]);

  // Sync device push tokens only on user/room identity change (not on every deadline mutation)
  useEffect(() => {
    if (!sessionUserId) return;
    syncPushTokensForSession(sessionUserId, profile.roomId).catch(() => {});
  }, [profile.roomId, sessionUserId, syncPushTokensForSession]);

  // Schedule OS-level Android/iOS reminders + low-power background sync
  useEffect(() => {
    if (!sessionUserId) {
      registeredBgUserRef.current = null;
      lastAlertSyncKeyRef.current = '';
      return;
    }

    if (registeredBgUserRef.current !== sessionUserId) {
      registeredBgUserRef.current = sessionUserId;
      initializePhoneNotifications(
        true,
        reminderPrefs.notificationSound,
        reminderPrefs.customSoundUri
      ).catch(() => {});
      registerBackgroundSyncAsync()
        .then((active) => {
          if (mountedRef.current) setBackgroundSyncActive(active);
        })
        .catch(() => {});
    }

    const scheduleSignature = JSON.stringify({
      d: deadlines.map((d) => `${d.id}:${d.dueAt}:${d.completed ? 1 : 0}:${d.courseCode}`),
      aLen: assets.length,
      p: reminderPrefs,
      c: courseAlerts,
    });

    if (lastAlertSyncKeyRef.current === scheduleSignature) {
      return;
    }

    const timer = setTimeout(() => {
      if (!mountedRef.current) return;
      lastAlertSyncKeyRef.current = scheduleSignature;
      void cacheReminderPrefs(reminderPrefs);
      syncUpcomingDeadlineAlerts({
        deadlines,
        reminderPrefs,
        courseAlerts,
      })
        .then((count) => {
          if (mountedRef.current) setScheduledAlertCount(count);
        })
        .catch(() => {});
      cancelMorningDigestAlerts().catch(() => {});
    }, 900);

    return () => clearTimeout(timer);
  }, [
    assets,
    courseAlerts,
    deadlines,
    reminderPrefs,
    sessionUserId,
  ]);

  const installedAppVersion = getInstalledAppVersion();
  const installedAppDisplayVersion = getInstalledAppDisplayVersion();
  const installedOtaPatchLabel = getActiveOtaPatchLabel();

  const refreshReliabilityStatus = useCallback(
    async (
      autoOpenIfNeeded = false
    ): Promise<ReliabilityPermissionStatus | null> => {
      if (Platform.OS === 'web') return null;
      if (mountedRef.current) setCheckingReliability(true);
      try {
        const status = await checkReliabilityPermissions();
        if (!mountedRef.current) return status;
        setReliabilityStatus(status);

        if (
          autoOpenIfNeeded &&
          Platform.OS === 'android' &&
          !status.allCriticalAllowed &&
          !hasAutoPromptedReliabilityRef.current
        ) {
          const snoozedUntil = await getReliabilityPromptSnoozedUntil();
          if (mountedRef.current && Date.now() > snoozedUntil) {
            hasAutoPromptedReliabilityRef.current = true;
            setReliabilityPromptVisible(true);
          }
        }
        return status;
      } catch {
        return null;
      } finally {
        if (mountedRef.current) setCheckingReliability(false);
      }
    },
    []
  );

  const openReliabilityPrompt = useCallback(async () => {
    triggerSelectionHaptic();
    setReliabilityPromptVisible(true);
    await refreshReliabilityStatus(false);
  }, [refreshReliabilityStatus]);

  const dismissReliabilityPrompt = useCallback((snoozeHours = 24) => {
    triggerSelectionHaptic();
    setReliabilityPromptVisible(false);
    if (snoozeHours > 0) {
      setReliabilityPromptSnoozedUntil(
        Date.now() + snoozeHours * 60 * 60 * 1000
      ).catch(() => {});
    }
  }, []);

  const requestBatteryAndAutoStartPermission = useCallback(
    async (
      target:
        | 'next'
        | 'notifications'
        | 'battery'
        | 'exact-alarm'
        | 'autostart' = 'next'
    ) => {
      triggerSelectionHaptic();
      const current =
        (await refreshReliabilityStatus(false)) ?? reliabilityStatus;

      if (
        target === 'notifications' ||
        (target === 'next' && !current?.notificationsAllowed)
      ) {
        await requestPhoneNotificationPermission();
        if (session) {
          void syncPushTokensForSession(session.user.id, profile.roomId);
        }
        await refreshReliabilityStatus(false);
        return;
      }

      if (
        target === 'exact-alarm' ||
        (target === 'next' && current?.exactAlarmsAllowed === false)
      ) {
        await requestExactAlarmPermission();
        await refreshReliabilityStatus(false);
        return;
      }

      await openAndroidBackgroundWhitelistSettings();
      await refreshReliabilityStatus(false);
    },
    [
      profile.roomId,
      refreshReliabilityStatus,
      reliabilityStatus,
      session,
      syncPushTokensForSession,
    ]
  );

  const openBatteryWhitelistSettings = useCallback(async () => {
    triggerSelectionHaptic();
    await openAndroidBackgroundWhitelistSettings();
    await refreshReliabilityStatus(false);
  }, [refreshReliabilityStatus]);

  useEffect(() => {
    if (!sessionUserId || Platform.OS === 'web') return;
    const timer = setTimeout(() => {
      void refreshReliabilityStatus(false);
    }, 900);
    const sub = AppState.addEventListener('change', (nextState) => {
      if (nextState === 'active') {
        void refreshReliabilityStatus(false);
      }
    });
    return () => {
      clearTimeout(timer);
      sub.remove();
    };
  }, [refreshReliabilityStatus, sessionUserId]);

  const sendTestPhoneAlert = useCallback(async () => {
    triggerSelectionHaptic();
    const sent = await sendImmediatePhoneAlert({
      title: 'Samay Alerts Active',
      body: 'Deadline updates and upcoming countdown reminders are enabled on this device.',
      bypassQuietHours: true,
    });
    if (sent) {
      showSuccessPopup(
        'Test Alert Sent',
        'Check your phone notification shade to confirm alerts are enabled.',
        'NOTIFICATIONS OK'
      );
    } else {
      showErrorPopup(
        'Notifications Permission Needed',
        'Please allow notifications for Samay in your phone Settings (or test inside the Android APK).'
      );
    }
  }, [showErrorPopup, showSuccessPopup]);

  // Sync live byte-level download progress from expo-updates when available
  useEffect(() => {
    if (
      isOtaSupported() &&
      otaStage === 'downloading' &&
      typeof updatesHook.downloadProgress === 'number' &&
      updatesHook.downloadProgress > 0
    ) {
      const mapped = 0.2 + Math.min(1, Math.max(0, updatesHook.downloadProgress)) * 0.68;
      setOtaProgress((prev) => Math.max(prev, mapped));
    }
  }, [otaStage, updatesHook.downloadProgress]);

  useEffect(() => {
    return () => {
      otaPreviewTimersRef.current.forEach((t) => clearTimeout(t));
      otaPreviewTimersRef.current = [];
    };
  }, []);

  const clearPreviewTimers = useCallback(() => {
    otaPreviewTimersRef.current.forEach((t) => clearTimeout(t));
    otaPreviewTimersRef.current = [];
  }, []);

  const dismissUpdateScreen = useCallback(() => {
    if (pendingApkUpdate) return;
    clearPreviewTimers();
    setShouldShowUpdateScreen(false);
  }, [clearPreviewTimers, pendingApkUpdate]);

  const openApkInstallPermissionSettings = useCallback(async () => {
    await openInstallUnknownAppsSettings();
  }, []);

  const startApkUpdateInstall = useCallback(async (target: AppPatchUpdate) => {
    if (apkInstallInFlightRef.current) {
      setShouldShowUpdateScreen(true);
      return;
    }

    if (
      !isInAppApkInstallerSupported() ||
      !isDirectApkDownloadUrl(target.downloadUrl)
    ) {
      setShouldShowUpdateScreen(false);
      setApkUpdateTarget(null);
      setPendingApkUpdate(null);
      setActivePatchUpdate(target);
      return;
    }

    apkInstallInFlightRef.current = true;
    clearPreviewTimers();
    setIsOtaPreviewMode(false);
    setActivePatchUpdate(null);
    setApkUpdateTarget(target);
    setOtaTargetVersion(target.versionLabel);
    setOtaError(null);
    setApkNeedsPermission(false);
    setOtaStage('downloading');
    setOtaProgress(0.04);
    setShouldShowUpdateScreen(true);
    setCheckingOtaPatch(true);

    try {
      const outcome = await downloadAndInstallApk(
        target.downloadUrl,
        target.versionLabel,
        (pct) => {
          if (mountedRef.current) {
            setOtaProgress(Math.max(0.05, Math.min(0.92, 0.05 + pct * 0.87)));
          }
        },
        target.id
      );

      if (!mountedRef.current) return;

      if (outcome.status === 'unsupported') {
        setShouldShowUpdateScreen(false);
        setApkUpdateTarget(null);
        setOtaStage('idle');
        setActivePatchUpdate(target);
        return;
      }

      if (outcome.status === 'permission_required') {
        setApkDownloadedFilePath(outcome.filePath ?? null);
        pendingApkPermissionFileRef.current = outcome.filePath ?? null;
        setApkNeedsPermission(true);
        setOtaStage('installing');
        setOtaProgress(0.95);
        return;
      }

      if (outcome.status === 'error') {
        setOtaStage('error');
        setOtaError(outcome.error || 'Failed to download APK update.');
        return;
      }

      setApkDownloadedFilePath(outcome.filePath ?? null);
      pendingApkPermissionFileRef.current = null;
      setApkNeedsPermission(false);
      setOtaProgress(1);
      setOtaStage('ready');
    } finally {
      apkInstallInFlightRef.current = false;
      if (mountedRef.current) {
        setCheckingOtaPatch(false);
      }
    }
  }, [clearPreviewTimers]);

  const installReadyApkNow = useCallback(async () => {
    if (apkDownloadedFilePath) {
      const outcome = await installDownloadedApkFile(apkDownloadedFilePath);
      if (!mountedRef.current) return;

      if (outcome.status === 'permission_required') {
        pendingApkPermissionFileRef.current =
          outcome.filePath ?? apkDownloadedFilePath;
        setApkNeedsPermission(true);
        setOtaStage('installing');
        setOtaProgress(0.95);
        return;
      }

      if (outcome.status === 'installer_launched') {
        pendingApkPermissionFileRef.current = null;
        setApkNeedsPermission(false);
        setOtaStage('ready');
        setOtaProgress(1);
        return;
      }

      setApkDownloadedFilePath(null);
    }

    if (apkUpdateTarget) {
      await startApkUpdateInstall(apkUpdateTarget);
    }
  }, [apkDownloadedFilePath, apkUpdateTarget, startApkUpdateInstall]);

  // Track latest available APK without force-hijacking the active screen away mid-session;
  // users can install from PatchUpdateModal or Profile -> Check for Update anytime.

  const checkForOtaPatch = useCallback(
    async (manual = false) => {
      if (apkInstallInFlightRef.current) {
        if (manual) setShouldShowUpdateScreen(true);
        return;
      }

      if (otaPatchReady && otaStage === 'ready') {
        setShouldShowUpdateScreen(true);
        return;
      }

      if (otaInFlightRef.current) {
        if (
          manual ||
          otaStage === 'downloading' ||
          otaStage === 'installing' ||
          otaStage === 'applying'
        ) {
          setShouldShowUpdateScreen(true);
        }
        return;
      }

      clearPreviewTimers();

      let newerApk: AppPatchUpdate | null =
        pendingApkUpdate && isRemoteUpdateNewer(pendingApkUpdate.versionLabel)
          ? pendingApkUpdate
          : null;

      if (
        isSupabaseConfigured &&
        isDeviceOnline() &&
        (session || isAuthenticated)
      ) {
        if (manual && mountedRef.current) {
          setCheckingOtaPatch(true);
        }
        try {
          const remoteApk = await fetchLatestAppUpdateRemote();
          if (mountedRef.current) {
            const validRemote =
              remoteApk &&
              !isPopupVersionLabel(remoteApk.versionLabel) &&
              !remoteApk.downloadUrl.trim().startsWith('none://');
            if (
              validRemote &&
              remoteApk &&
              isRemoteUpdateNewer(remoteApk.versionLabel)
            ) {
              newerApk = remoteApk;
              latestUpdateIdRef.current = remoteApk.id;
              setPendingApkUpdate(remoteApk);
            } else if (remoteApk !== undefined) {
              newerApk = null;
              setPendingApkUpdate(null);
            }
          }
        } catch {
          // keep cached pendingApkUpdate on transient network errors
        } finally {
          if (manual && mountedRef.current) {
            setCheckingOtaPatch(false);
          }
        }
      }

      if (manual && newerApk && mountedRef.current) {
        await startApkUpdateInstall(newerApk);
        return;
      }

      if (!isOtaSupported()) {
        if (!manual) return;

        if (!__DEV__ && Platform.OS !== 'web') {
          setShouldShowUpdateScreen(false);
          showSuccessPopup(
            'Up to Date',
            `Samay APK v${installedAppVersion} is already on the latest release.`,
            'LATEST APK'
          );
          return;
        }

        // Manual check in local dev / web preview: check live manifest status & show interactive progress screen
        setApkUpdateTarget(null);
        setIsOtaPreviewMode(true);
        setCheckingOtaPatch(true);
        setOtaError(null);
        setOtaStage('checking');
        setOtaProgress(0.12);
        setShouldShowUpdateScreen(true);

        const health = await fetchLiveOtaServerStatus(
          Updates.runtimeVersion || '2.3.2'
        );
        if (!mountedRef.current) return;

        setOtaTargetVersion(
          health?.versionLabel || `v${installedAppVersion}-patch`
        );
        setOtaStage('downloading');
        setOtaProgress(0.28);

        const steps: Array<{ delay: number; stage: OtaUpdateStage; progress: number }> = [
          { delay: 450, stage: 'downloading', progress: 0.56 },
          { delay: 900, stage: 'downloading', progress: 0.82 },
          { delay: 1350, stage: 'installing', progress: 0.94 },
          { delay: 1950, stage: 'ready', progress: 1 },
        ];
        steps.forEach((step) => {
          const timer = setTimeout(() => {
            if (!mountedRef.current) return;
            setOtaStage(step.stage);
            setOtaProgress(step.progress);
            if (step.stage === 'ready') {
              setOtaPatchReady(true);
              setCheckingOtaPatch(false);
            }
          }, step.delay);
          otaPreviewTimersRef.current.push(timer);
        });
        return;
      }

      otaInFlightRef.current = true;
      setApkUpdateTarget(null);
      setIsOtaPreviewMode(false);
      if (mountedRef.current) {
        setCheckingOtaPatch(true);
        setOtaError(null);
        setOtaStage('checking');
        setOtaProgress(0.1);
        if (manual) {
          setShouldShowUpdateScreen(true);
        }
      }
      lastOtaCheckAtRef.current = Date.now();

      try {
        const availability = await checkForRemoteOtaAvailability();
        if (!mountedRef.current) return;

        if (availability.error) {
          setOtaStage('error');
          setOtaError(availability.error);
          if (manual) {
            setShouldShowUpdateScreen(true);
          }
          return;
        }

        if (!availability.available) {
          setOtaStage('up_to_date');
          setOtaProgress(1);
          if (manual) {
            setShouldShowUpdateScreen(false);
            if (newerApk) {
              await startApkUpdateInstall(newerApk);
            } else {
              showSuccessPopup(
                'Up to Date',
                `Samay APK v${installedAppVersion} already has the latest update.`,
                'LATEST VERSION'
              );
            }
          }
          return;
        }

        // Newer update found: always show the update progress window (never silent in background)
        setOtaTargetVersion(availability.versionLabel ?? null);
        setOtaStage('downloading');
        setOtaProgress(0.22);
        setShouldShowUpdateScreen(true);

        const fetched = await fetchRemoteOtaPackage();
        if (!mountedRef.current) return;

        if (fetched.error) {
          setOtaStage('error');
          setOtaError(fetched.error);
          return;
        }

        if (!fetched.downloaded && !otaPatchReady) {
          setOtaStage('up_to_date');
          setOtaProgress(1);
          if (manual) {
            setShouldShowUpdateScreen(false);
            if (newerApk) {
              await startApkUpdateInstall(newerApk);
            } else {
              showSuccessPopup(
                'Up to Date',
                `Samay APK v${installedAppVersion} already has the latest update.`,
                'LATEST VERSION'
              );
            }
          } else {
            setShouldShowUpdateScreen(false);
          }
          return;
        }

        setOtaStage('installing');
        setOtaProgress(0.94);
        await new Promise((resolve) => setTimeout(resolve, 650));
        if (!mountedRef.current) return;

        setOtaStage('applying');
        setOtaProgress(1);
        await new Promise((resolve) => setTimeout(resolve, 550));
        if (!mountedRef.current) return;

        const applied = await applyDownloadedOtaPatch();
        if (!applied && mountedRef.current) {
          setOtaStage('ready');
          setOtaProgress(1);
          setOtaPatchReady(true);
        }
      } finally {
        otaInFlightRef.current = false;
        if (mountedRef.current) setCheckingOtaPatch(false);
      }
    },
    [
      clearPreviewTimers,
      installedAppVersion,
      isAuthenticated,
      otaPatchReady,
      otaStage,
      pendingApkUpdate,
      session,
      showSuccessPopup,
      startApkUpdateInstall,
    ]
  );

  const applyOtaPatchNow = useCallback(async () => {
    if (!isOtaSupported()) {
      clearPreviewTimers();
      setShouldShowUpdateScreen(false);
      setOtaPatchReady(false);
      setOtaStage('up_to_date');
      setCheckingOtaPatch(false);
      showSuccessPopup(
        'Update Applied (Local Preview)',
        'Restart & Apply works live inside release Android APK builds.',
        'APPLIED'
      );
      return;
    }

    const reloaded = await applyDownloadedOtaPatch();
    if (!reloaded && mountedRef.current) {
      setOtaPatchReady(false);
      setShouldShowUpdateScreen(false);
      showSuccessPopup(
        'Patch Ready',
        'The patch will apply automatically next time you open Samay.',
        'QUEUED'
      );
    }
  }, [clearPreviewTimers, showSuccessPopup]);

  const dismissOtaPatch = useCallback(() => {
    setOtaPatchReady(false);
  }, []);

  // Automatically check immediately on cold boot (including right after Clear App Data before login)
  useEffect(() => {
    if (!authReady || didStartupOtaCheckRef.current) return;
    didStartupOtaCheckRef.current = true;
    if (!isOtaSupported()) return;
    const timer = setTimeout(() => {
      void checkForOtaPatch(false);
    }, 350);
    return () => clearTimeout(timer);
  }, [authReady, checkForOtaPatch]);

  // Also check on login / account switch
  useEffect(() => {
    if (!authReady || (!session && !isAuthenticated)) {
      lastEntryCheckedKeyRef.current = null;
      return;
    }
    const entryKey = session?.user?.id ?? 'authenticated';
    if (lastEntryCheckedKeyRef.current === entryKey) return;
    lastEntryCheckedKeyRef.current = entryKey;

    if (!isOtaSupported()) return;
    if (Date.now() - lastOtaCheckAtRef.current < 15_000) return;
    const timer = setTimeout(() => {
      void checkForOtaPatch(false);
    }, 900);
    return () => clearTimeout(timer);
  }, [authReady, checkForOtaPatch, isAuthenticated, session]);

  // Hydrate background-synced cache immediately & resync/recheck permissions on foreground
  useEffect(() => {
    const subscription = AppState.addEventListener('change', (nextState) => {
      if (nextState === 'active') {
        const pendingPermFile = pendingApkPermissionFileRef.current;
        if (pendingPermFile) {
          void canInstallUnknownApps().then((allowed) => {
            if (!allowed || !mountedRef.current) return;
            pendingApkPermissionFileRef.current = null;
            setApkNeedsPermission(false);
            void installDownloadedApkFile(pendingPermFile).then((res) => {
              if (!mountedRef.current) return;
              if (res.status === 'installer_launched') {
                setOtaStage('ready');
                setOtaProgress(1);
              }
            });
          });
        }
        const cooldownMs = Updates.isEmbeddedLaunch ? 10_000 : 90_000;
        if (
          isOtaSupported() &&
          Date.now() - lastOtaCheckAtRef.current > cooldownMs
        ) {
          void checkForOtaPatch(false);
        }
        const activeSession = sessionRef.current;
        const staleSync = Date.now() - lastSyncAtRef.current > 15_000;
        if (activeSession) {
          if (!hasHydratedCacheRef.current) {
            hydrateFromCache(activeSession.user.id).catch(() => {});
          }
          refreshReliabilityStatus(false).catch(() => {});
          if (staleSync && isSupabaseConfigured && isDeviceOnline()) {
            void syncFromSupabase(activeSession);
          }
        } else if (
          staleSync &&
          isAuthenticated &&
          isSupabaseConfigured &&
          isDeviceOnline()
        ) {
          void recoverSessionAndSync();
        }
      }
    });
    return () => subscription.remove();
  }, [
    checkForOtaPatch,
    hydrateFromCache,
    isAuthenticated,
    recoverSessionAndSync,
    refreshReliabilityStatus,
    sessionUserId,
    syncFromSupabase,
  ]);

  // Auto-remove deadlines once their due time passes (runs every 60s only while active to save battery)
  useEffect(() => {
    if (deadlines.length === 0) return;
    const timer = setInterval(() => {
      if (AppState.currentState !== 'active') return;
      const now = Date.now();
      setDeadlines((prev) => {
        if (!prev.some((d) => d.dueAt <= now)) return prev;
        return filterActiveDeadlines(prev, now);
      });
    }, 60_000);
    return () => clearInterval(timer);
  }, [deadlines.length]);

  // Automatically flush cached offline deadline completion ticks once network returns
  useEffect(() => {
    if (!sessionUserId || pendingCompletionCount === 0 || !isSupabaseConfigured) {
      return;
    }

    const tryFlush = async () => {
      if (AppState.currentState !== 'active' || !isDeviceOnline()) return;
      const activeSession = sessionRef.current;
      if (!activeSession) return;
      const flushed = await flushPendingCompletions(activeSession.user.id);
      if (flushed > 0 && mountedRef.current) {
        await syncFromSupabase(activeSession);
      }
    };

    const intervalId = setInterval(() => {
      void tryFlush();
    }, 30_000);

    if (Platform.OS === 'web' && typeof window !== 'undefined') {
      const onOnline = () => {
        void tryFlush();
      };
      window.addEventListener('online', onOnline);
      return () => {
        clearInterval(intervalId);
        window.removeEventListener('online', onOnline);
      };
    }

    return () => clearInterval(intervalId);
  }, [
    flushPendingCompletions,
    pendingCompletionCount,
    sessionUserId,
    syncFromSupabase,
  ]);

  const refreshRemoteData = useCallback(async () => {
    if (!isSupabaseConfigured) {
      showErrorPopup(
        'Sync Failed',
        'Cloud sync service is unavailable.',
        'SYNC_UNAVAILABLE'
      );
      return;
    }
    if (!isDeviceOnline()) {
      showErrorPopup(
        'Sync Failed',
        'Internet connection is required to sync new updates.',
        'OFFLINE'
      );
      return;
    }
    if (!session && !isAuthenticated) {
      showErrorPopup(
        'Sync Failed',
        'Active session required. Please sign in again.',
        'SIGN_IN_REQUIRED'
      );
      return;
    }

    const result = session
      ? await syncFromSupabase(session)
      : await recoverSessionAndSync();
    if (result?.error) {
      showErrorPopup('Sync Failed', result.error, result.code);
    } else {
      showSuccessPopup(
        'Cloud Synced',
        'Latest updates refreshed.',
        'SYNCED'
      );
    }
  }, [
    isAuthenticated,
    recoverSessionAndSync,
    session,
    showErrorPopup,
    showSuccessPopup,
    syncFromSupabase,
  ]);

  const refreshRoomMembers = useCallback(async () => {
    if (!isSupabaseConfigured || !isDeviceOnline() || !session) return;
    if (!profile.roomId) {
      if (mountedRef.current) {
        setRoomMembers([]);
        setRoomMembersUnavailable(false);
      }
      return;
    }
    try {
      const [res, presenceMap] = await Promise.all([
        fetchRoomMembersRemote(profile.roomId),
        fetchRoomPresenceRemote(profile.roomId),
      ]);
      if (!mountedRef.current) return;
      if (!res.rpcUnavailable) {
        const scoped = applyMemberPresence(
          res.members.filter((m) => m.roomId === profile.roomId),
          presenceMap
        );
        setRoomMembers(scoped);
        setRoomMembersUnavailable(false);
        const roomMeta = scoped.find(
          (m) => m.roomName || m.roomCode || m.semesterBadge
        );
        if (roomMeta) {
          setProfile((prev) => {
            if (prev.roomId !== profile.roomId) return prev;
            const nextName = roomMeta.roomName ?? prev.roomName;
            const nextCode = roomMeta.roomCode ?? prev.roomCode;
            const nextBadge = roomMeta.semesterBadge ?? prev.semesterBadge;
            if (
              nextName === prev.roomName &&
              nextCode === prev.roomCode &&
              nextBadge === prev.semesterBadge
            ) {
              return prev;
            }
            return {
              ...prev,
              roomName: nextName,
              roomCode: nextCode,
              semesterBadge: nextBadge,
            };
          });
        }
      } else if (role !== 'admin') {
        setRoomMembersUnavailable(true);
      }
    } catch {
      // Silent refresh avoids interrupting active navigation
    }
  }, [applyMemberPresence, profile.roomId, role, session]);

  const setThemeMode = useCallback((nextMode: ThemeMode) => {
    setThemeModeState(nextMode);
    AsyncStorage.setItem(THEME_MODE_STORAGE_KEY, nextMode).catch(() => {});
  }, []);

  const toggleTheme = useCallback(() => {
    triggerSelectionHaptic();
    setThemeModeState((prev) => {
      const next = prev === 'light' ? 'dark' : 'light';
      AsyncStorage.setItem(THEME_MODE_STORAGE_KEY, next).catch(() => {});
      return next;
    });
  }, []);

  const setFontPreset = useCallback((preset: AppFontPresetId) => {
    triggerSelectionHaptic();
    const safePreset: AppFontPresetId = isValidFontPresetId(preset) ? preset : 'default';
    setFontPresetState(safePreset);
    AsyncStorage.setItem(FONT_PRESET_STORAGE_KEY, safePreset).catch(() => {});
  }, []);

  const saveCustomTheme = useCallback(
    async (mode: ThemeMode, palette: CustomThemePalette) => {
      const nextMap: CustomThemesMap = {
        ...customThemes,
        [mode]: {
          primary: palette.primary,
          background: palette.background,
        },
      };
      setCustomThemes(nextMap);
      setThemeModeState(mode);
      try {
        await Promise.all([
          AsyncStorage.setItem(CUSTOM_THEMES_STORAGE_KEY, JSON.stringify(nextMap)),
          AsyncStorage.setItem(THEME_MODE_STORAGE_KEY, mode),
        ]);
      } catch {
        // Ignore storage write error; live state already applied
      }
      showSuccessPopup(
        'Theme Applied',
        `Your custom ${mode === 'dark' ? 'Dark' : 'Light'} theme colors are now live across Samay.`,
        'SAVED'
      );
    },
    [customThemes, showSuccessPopup]
  );

  const resetCustomTheme = useCallback(
    async (mode: ThemeMode) => {
      const nextMap: CustomThemesMap = { ...customThemes };
      delete nextMap[mode];
      setCustomThemes(nextMap);
      setThemeModeState(mode);
      try {
        await Promise.all([
          AsyncStorage.setItem(CUSTOM_THEMES_STORAGE_KEY, JSON.stringify(nextMap)),
          AsyncStorage.setItem(THEME_MODE_STORAGE_KEY, mode),
        ]);
      } catch {
        // Ignore storage write error; live reset already applied
      }
      showSuccessPopup(
        'Default Restored',
        `Restored default ${mode === 'dark' ? 'Dark' : 'Light'} theme colors.`,
        'RESET'
      );
    },
    [customThemes, showSuccessPopup]
  );

  const setRole = useCallback(
    (nextRole: UserRole) => {
      triggerSelectionHaptic();
      const prevRole = role;
      const check = requireSupabaseOnlineSession('Role Update Failed');
      if ('error' in check) return;

      setRoleState(nextRole);
      setProfile((prev) => ({ ...prev, role: nextRole }));

      updateProfileField(check.user.id, { role: nextRole })
        .then(() => {
          showSuccessPopup(
            'Role Updated',
            `Account role updated to "${nextRole}".`,
            'UPDATED'
          );
        })
        .catch((err) => {
          setRoleState(prevRole);
          setProfile((prev) => ({ ...prev, role: prevRole }));
          const { message, code } = extractErrorInfo(
            err,
            'Failed to update role.'
          );
          showErrorPopup('Role Sync Failed', message, code);
        });
    },
    [requireSupabaseOnlineSession, role, showErrorPopup, showSuccessPopup]
  );

  const toggleSearch = useCallback(() => {
    triggerSelectionHaptic();
    setIsSearchOpen((prev) => {
      if (prev) setSearchQuery('');
      return !prev;
    });
  }, []);

  const closeSearch = useCallback(() => {
    setIsSearchOpen(false);
    setSearchQuery('');
  }, []);

  const toggleDeadlineComplete = useCallback(
    (id: string) => {
      const activeUserId =
        session?.user?.id ??
        (profile.id !== 'default-profile' ? profile.id : null);
      if (!activeUserId) {
        showErrorPopup(
          'Sign In Required',
          'Please sign in once to track deadline completion.'
        );
        return;
      }

      const currentItem = deadlines.find((d) => d.id === id);
      if (!currentItem) {
        showErrorPopup('Deadline Not Found', 'Unable to locate this deadline.');
        return;
      }

      const nextState = !currentItem.completed;
      if (nextState) {
        triggerSuccessHaptic();
      } else {
        triggerImpactHaptic();
      }

      const updatedDeadlines = deadlines.map((item) =>
        item.id === id ? { ...item, completed: nextState } : item
      );
      setDeadlines(updatedDeadlines);

      // Always persist the updated completion state in local UI cache right away
      readCachedAppState(activeUserId)
        .then((cached) => {
          if (!cached) return;
          return writeCachedAppState(activeUserId, {
            ...cached,
            deadlines: updatedDeadlines,
            savedAt: Date.now(),
          });
        })
        .catch(() => {});

      const queueOfflineTick = async () => {
        const nextQueue = await upsertPendingCompletion(
          activeUserId,
          id,
          nextState
        );
        if (mountedRef.current) setPendingCompletionCount(nextQueue.length);
      };

      if (!isSupabaseConfigured || !isDeviceOnline()) {
        void queueOfflineTick();
        showSuccessPopup(
          'Saved Offline',
          nextState
            ? 'Completion saved in cache and will sync automatically when internet returns.'
            : 'Pending status saved in cache and will sync when online.',
          'CACHED OFFLINE'
        );
        return;
      }

      toggleDeadlineCompletionRemote(id, activeUserId, nextState)
        .then(async () => {
          const remaining = await removePendingCompletions(activeUserId, [id]);
          if (mountedRef.current) setPendingCompletionCount(remaining.length);
          showSuccessPopup(
            'Status Updated',
            nextState
              ? 'Deadline marked completed.'
              : 'Deadline marked pending.',
            'UPDATED'
          );
        })
        .catch(async (err) => {
          if (isNetworkError(err)) {
            await queueOfflineTick();
            showSuccessPopup(
              'Saved Offline',
              nextState
                ? 'No internet — completion saved in cache and will sync automatically when online.'
                : 'No internet — status saved in cache and will sync when online.',
              'CACHED OFFLINE'
            );
            return;
          }
          setDeadlines((prev) =>
            prev.map((item) =>
              item.id === id ? { ...item, completed: !nextState } : item
            )
          );
          const { message, code } = extractErrorInfo(
            err,
            'Failed to update deadline status.'
          );
          showErrorPopup('Deadline Update Failed', message, code);
        });
    },
    [deadlines, profile.id, session?.user?.id, showErrorPopup, showSuccessPopup]
  );

  const canPublish = role === 'admin' || role === 'cr_faculty';

  useEffect(() => {
    if (!canPublish && isCreateSheetOpen) {
      setIsCreateSheetOpen(false);
    }
  }, [canPublish, isCreateSheetOpen]);

  const resolveCourseCode = useCallback(
    (subjectName: string) => resolveCourseCodeFallback(subjectName, subjects),
    [subjects]
  );

  const addDeadline = useCallback(
    async (input: NewDeadlineInput): Promise<{ error?: string }> => {
      const check = requireSupabaseOnlineSession('Deadline Publish Failed');
      if ('error' in check) return check;

      if (!canPublish) {
        return reportActionError(
          'Access Denied',
          'Only Admins or CR can publish deadlines.',
          'Access denied.'
        );
      }
      if (role === 'cr_faculty' && !profile.roomId) {
        return reportActionError(
          'Room Required',
          'Your account must be assigned to a class room to post deadlines.',
          'Room required.'
        );
      }

      const courseCode = resolveCourseCode(input.subject);
      const postedBy = role === 'cr_faculty' ? 'CR' : 'Faculty';
      const resolvedRoomId =
        role === 'admin' && 'roomId' in input
          ? input.roomId ?? undefined
          : profile.roomId;

      try {
        const created = await createDeadlineRemote({
          ...input,
          courseCode,
          userId: check.user.id,
          roomId: resolvedRoomId,
          postedBy,
        });
        setDeadlines((prev) => [created, ...prev]);
        showSuccessPopup(
          'Deadline Published',
          `"${created.title}" has been published.`,
          'SAVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Deadline Publish Failed',
          err,
          'Failed to publish course deadline.'
        );
      }
    },
    [
      canPublish,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      resolveCourseCode,
      role,
      showSuccessPopup,
    ]
  );

  const updateDeadline = useCallback(
    async (
      deadlineId: string,
      input: NewDeadlineInput
    ): Promise<{ error?: string }> => {
      const check = requireSupabaseOnlineSession('Deadline Update Failed');
      if ('error' in check) return check;

      if (!canPublish) {
        return reportActionError(
          'Access Denied',
          'Only Admins or CR can update deadlines.',
          'Access denied.'
        );
      }

      const courseCode = resolveCourseCode(input.subject);
      const hasExplicitRoom = role === 'admin' && 'roomId' in input;

      try {
        const updated = await updateDeadlineRemote(deadlineId, {
          title: input.title,
          subject: input.subject,
          courseCode,
          type: input.type,
          dueAt: input.dueAt,
          hoursFromNow: input.hoursFromNow,
          description: input.description,
          submissionMode: input.submissionMode,
          roomId: input.roomId ?? undefined,
          hasExplicitRoom,
        });
        setDeadlines((prev) =>
          prev.map((d) =>
            d.id === deadlineId ? { ...updated, completed: d.completed } : d
          )
        );
        showSuccessPopup(
          'Deadline Updated',
          `"${updated.title}" has been updated.`,
          'UPDATED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Deadline Update Failed',
          err,
          'Failed to update deadline.'
        );
      }
    },
    [
      canPublish,
      reportActionError,
      requireSupabaseOnlineSession,
      resolveCourseCode,
      role,
      showSuccessPopup,
    ]
  );

  const addAsset = useCallback(
    async (input: NewAssetInput): Promise<{ error?: string }> => {
      const check = requireSupabaseOnlineSession('Asset Upload Failed');
      if ('error' in check) return check;

      if (!canPublish) {
        return reportActionError(
          'Access Denied',
          'Only Admins or CR can upload course assets.',
          'Access denied.'
        );
      }
      if (role === 'cr_faculty' && !profile.roomId) {
        return reportActionError(
          'Room Required',
          'Your account must be assigned to a class room to upload assets.',
          'Room required.'
        );
      }

      const courseCode = resolveCourseCode(input.subject);
      const uploaderRole = role === 'cr_faculty' ? 'CR' : 'Faculty';
      const resolvedRoomId =
        role === 'admin' && 'roomId' in input
          ? input.roomId ?? undefined
          : profile.roomId;

      try {
        const created = await createAssetRemote({
          ...input,
          courseCode,
          userId: check.user.id,
          roomId: resolvedRoomId,
          uploaderRole,
          uploaderName: profile.fullName,
        });
        setAssets((prev) => [created, ...prev]);
        showSuccessPopup(
          'Asset Uploaded',
          `"${created.title}" has been uploaded.`,
          'SAVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Asset Upload Failed',
          err,
          'Failed to upload course asset.'
        );
      }
    },
    [
      canPublish,
      profile.fullName,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      resolveCourseCode,
      role,
      showSuccessPopup,
    ]
  );

  const addAssetsBatch = useCallback(
    async (
      inputs: NewAssetInput[]
    ): Promise<{ error?: string; count: number }> => {
      if (inputs.length === 0) return { count: 0 };
      const check = requireSupabaseOnlineSession('Asset Upload Failed');
      if ('error' in check) return { error: check.error, count: 0 };

      if (!canPublish) {
        const res = reportActionError(
          'Access Denied',
          'Only Admins or CR can upload course assets.',
          'Access denied.'
        );
        return { error: res.error, count: 0 };
      }
      if (role === 'cr_faculty' && !profile.roomId) {
        const res = reportActionError(
          'Room Required',
          'Your account must be assigned to a class room to upload assets.',
          'Room required.'
        );
        return { error: res.error, count: 0 };
      }

      const uploaderRole = role === 'cr_faculty' ? 'CR' : 'Faculty';
      const createdItems: AssetItem[] = [];

      try {
        for (const itemInput of inputs) {
          const courseCode = resolveCourseCode(itemInput.subject);
          const resolvedRoomId =
            role === 'admin' && 'roomId' in itemInput
              ? itemInput.roomId ?? undefined
              : profile.roomId;
          const created = await createAssetRemote({
            ...itemInput,
            courseCode,
            userId: check.user.id,
            roomId: resolvedRoomId,
            uploaderRole,
            uploaderName: profile.fullName,
          });
          createdItems.push(created);
        }

        if (createdItems.length > 0) {
          setAssets((prev) => [...createdItems.reverse(), ...prev]);
          showSuccessPopup(
            createdItems.length === 1
              ? 'Asset Uploaded'
              : `${createdItems.length} Files Uploaded`,
            createdItems.length === 1
              ? `"${createdItems[0].title}" has been uploaded.`
              : `${createdItems.length} course files are now available.`,
            'SAVED'
          );
        }
        return { count: createdItems.length };
      } catch (err: unknown) {
        if (createdItems.length > 0) {
          setAssets((prev) => [...createdItems.reverse(), ...prev]);
        }
        const res = reportActionError(
          'Asset Upload Failed',
          err,
          'Failed to upload course files.'
        );
        return { error: res.error, count: createdItems.length };
      }
    },
    [
      canPublish,
      profile.fullName,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      resolveCourseCode,
      role,
      showSuccessPopup,
    ]
  );

  const markAssetOfflineCached = useCallback(
    (assetId: string) => {
      setAssets((prev) => {
        const next = prev.map((a) =>
          a.id === assetId ? { ...a, offlineCached: true } : a
        );
        const uid =
          session?.user?.id ??
          (profile.id !== 'default-profile' ? profile.id : null);
        if (uid) {
          readCachedAppState(uid)
            .then((cached) => {
              if (!cached) return;
              return writeCachedAppState(uid, {
                ...cached,
                assets: cached.assets.map((a) =>
                  a.id === assetId ? { ...a, offlineCached: true } : a
                ),
                savedAt: Date.now(),
              });
            })
            .catch(() => {});
        }
        return next;
      });
    },
    [profile.id, session?.user?.id]
  );

  const updateAsset = useCallback(
    async (
      assetId: string,
      input: NewAssetInput
    ): Promise<{ error?: string }> => {
      const check = requireSupabaseOnlineSession('Asset Update Failed');
      if ('error' in check) return check;

      if (!canPublish) {
        return reportActionError(
          'Access Denied',
          'Only Admins or CR can update files or assets.',
          'Access denied.'
        );
      }

      const existing = assets.find((a) => a.id === assetId);
      const courseCode = resolveCourseCode(input.subject);
      const hasExplicitRoom = role === 'admin' && 'roomId' in input;

      try {
        const updated = await updateAssetRemote(assetId, {
          title: input.title,
          subject: input.subject,
          courseCode,
          category: input.category,
          fileType: input.fileType,
          sizeLabel: input.sizeLabel,
          summary: input.summary,
          pickedFile: input.pickedFile,
          existingStoragePath: existing?.storagePath,
          existingFileUrl: existing?.fileUrl,
          roomId: input.roomId ?? undefined,
          hasExplicitRoom,
        });
        setAssets((prev) => prev.map((a) => (a.id === assetId ? updated : a)));
        showSuccessPopup(
          'Asset Updated',
          `"${updated.title}" has been updated.`,
          'UPDATED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Asset Update Failed',
          err,
          'Failed to update course asset.'
        );
      }
    },
    [
      assets,
      canPublish,
      reportActionError,
      requireSupabaseOnlineSession,
      resolveCourseCode,
      role,
      showSuccessPopup,
    ]
  );

  const toggleCourseAlert = useCallback(
    (courseCode: string) => {
      triggerSelectionHaptic();
      const check = requireSupabaseOnlineSession('Alert Update Failed');
      if ('error' in check) return;

      const prevAlerts = courseAlerts;
      const currentEnabled = prevAlerts[courseCode] !== false;
      const next = { ...prevAlerts, [courseCode]: !currentEnabled };
      setCourseAlerts(next);

      updateProfileField(check.user.id, { course_alerts: next })
        .then(() => {
          showToast(
            `${courseCode} alerts ${!currentEnabled ? 'enabled' : 'muted'}.`
          );
        })
        .catch((err) => {
          setCourseAlerts(prevAlerts);
          const { message, code } = extractErrorInfo(
            err,
            'Failed to update course alert.'
          );
          showErrorPopup('Alert Update Failed', message, code);
        });
    },
    [courseAlerts, requireSupabaseOnlineSession, showErrorPopup, showToast]
  );

  const setAllCourseAlerts = useCallback(
    (enabled: boolean) => {
      triggerSelectionHaptic();
      const check = requireSupabaseOnlineSession('Alert Update Failed');
      if ('error' in check) return;

      const prevAlerts = courseAlerts;
      const next: Record<string, boolean> = { ...prevAlerts };
      const activeSubjects =
        role === 'admin'
          ? subjects
          : subjects.filter(
              (s) => !s.roomId || !profile.roomId || s.roomId === profile.roomId
            );
      for (const s of activeSubjects) {
        if (s.code) next[s.code] = enabled;
      }
      setCourseAlerts(next);

      updateProfileField(check.user.id, { course_alerts: next })
        .then(() => {
          showToast(
            enabled
              ? 'All course alerts enabled.'
              : 'All course alerts muted.'
          );
        })
        .catch((err) => {
          setCourseAlerts(prevAlerts);
          const { message, code } = extractErrorInfo(
            err,
            'Failed to update course alerts.'
          );
          showErrorPopup('Alert Update Failed', message, code);
        });
    },
    [
      courseAlerts,
      profile.roomId,
      requireSupabaseOnlineSession,
      role,
      showErrorPopup,
      showToast,
      subjects,
    ]
  );

  const updateReminderPrefs = useCallback(
    (patch: Partial<ReminderPrefs>) => {
      triggerSelectionHaptic();
      const prevPrefs = reminderPrefs;
      const next = normalizeReminderPrefs({ ...prevPrefs, ...patch });
      const soundTouched =
        'notificationSound' in patch ||
        'customSoundUri' in patch ||
        'customSoundName' in patch;

      setReminderPrefs(next);
      void cacheReminderPrefs(next);
      if (soundTouched) {
        void saveDeviceSoundPrefs(next);
        void ensureAndroidChannel(next.notificationSound, next.customSoundUri);
        void previewNotificationSound(
          next.notificationSound,
          next.customSoundUri
        );
        if (session?.user?.id) {
          void syncPushTokensForSession(session.user.id, profile.roomId, next);
        }
      }

      const activeUid =
        session?.user?.id ??
        (profile.id !== 'default-profile' ? profile.id : null);
      if (activeUid) {
        readCachedAppState(activeUid)
          .then((cached) => {
            if (!cached) return;
            return writeCachedAppState(activeUid, {
              ...cached,
              reminderPrefs: next,
              savedAt: Date.now(),
            });
          })
          .catch(() => {});
      }

      if (!isSupabaseConfigured || !isDeviceOnline() || !session?.user?.id) {
        showToast(
          soundTouched
            ? 'Notification sound saved on this device.'
            : 'Notification settings saved locally.'
        );
        return;
      }

      updateProfileField(session.user.id, { reminder_prefs: next })
        .then(() => {
          showToast(
            soundTouched
              ? 'Notification sound saved on device.'
              : 'Notification settings updated.'
          );
        })
        .catch(() => {
          // Local device preferences remain saved even if cloud sync fails
          showToast('Saved locally on this device.');
        });
    },
    [
      profile.id,
      profile.roomId,
      reminderPrefs,
      session?.user?.id,
      showToast,
      syncPushTokensForSession,
    ]
  );

  const toggleReminderPref = useCallback(
    (key: keyof ReminderPrefs) => {
      const currentVal = Boolean(reminderPrefs[key]);
      updateReminderPrefs({ [key]: !currentVal } as Partial<ReminderPrefs>);
    },
    [reminderPrefs, updateReminderPrefs]
  );

  const openCreateSheet = useCallback(
    (initialTab: 'deadline' | 'asset' | 'notice' = 'deadline') => {
      if (!canPublish) {
        reportActionError(
          'Access Restricted',
          'Only Admins or CR can post deadlines or upload files.',
          'Permission required.'
        );
        return;
      }
      triggerImpactHaptic();
      setCreateTab(initialTab);
      setIsCreateSheetOpen(true);
    },
    [canPublish, reportActionError]
  );

  const closeCreateSheet = useCallback(() => {
    setIsCreateSheetOpen(false);
  }, []);

  const previewAsset = useMemo(
    () => assets.find((a) => a.id === previewAssetId) ?? null,
    [assets, previewAssetId]
  );

  const openPreviewAsset = useCallback((asset: AssetItem) => {
    triggerSelectionHaptic();
    setPreviewAssetId(asset.id);
  }, []);

  const closePreviewAsset = useCallback(() => {
    setPreviewAssetId(null);
  }, []);

  const verifyRoomCode = useCallback(
    async (code: string): Promise<ClassRoom | null> => {
      const normalized = code.trim().toUpperCase();
      if (!normalized) return null;

      if (!isSupabaseConfigured) {
        showErrorPopup(
          'Service Unavailable',
          'Cannot verify secret room code right now.',
          'SYNC_UNAVAILABLE'
        );
        return null;
      }
      if (!isDeviceOnline()) {
        showErrorPopup(
          'No Internet Connection',
          'Internet connection is required to verify the secret room code.',
          'OFFLINE'
        );
        return null;
      }

      try {
        return await verifySecretRoomCodeRemote(normalized);
      } catch (err) {
        if (isSchemaMissingError(err)) {
          const { code: errCode } = extractErrorInfo(err, '');
          showErrorPopup(
            'Service Setup Pending',
            'Room verification service is not ready yet. Contact your administrator.',
            errCode || 'PGRST202'
          );
        } else {
          const { message, code: errCode } = extractErrorInfo(
            err,
            'Failed to verify secret room code.'
          );
          showErrorPopup('Room Verification Failed', message, errCode);
        }
        return null;
      }
    },
    [showErrorPopup]
  );

  const signInWithEmail = useCallback(
    async (
      email: string,
      password: string,
      options?: { silent?: boolean }
    ): Promise<{ error?: string }> => {
      const identifier = email.trim();
      const silent = Boolean(options?.silent);

      if (!isSupabaseConfigured) {
        return reportActionError(
          'Service Unavailable',
          'Cloud authentication service is unavailable.',
          'Service unavailable.',
          silent
        );
      }
      if (!isDeviceOnline()) {
        return reportActionError(
          'No Internet Connection',
          'Internet connection is required to sign in.',
          'No internet connection.',
          silent
        );
      }

      // Admin shortcut "maxpain" maps to the admin email and verifies server-side via Supabase Auth
      if (identifier.toLowerCase() === 'maxpain') {
        try {
          const { data, error: signInErr } =
            await supabase.auth.signInWithPassword({
              email: 'maxpain@academicshub.com',
              password,
            });
          if (data.session) {
            explicitSignOutRef.current = false;
            triggerSuccessHaptic();
            setSession(data.session);
            setIsAuthenticated(true);
            void writeAuthVaultRecord({
              userId: data.session.user.id,
              email: data.session.user.email || 'maxpain@academicshub.com',
              password,
              accessToken: data.session.access_token,
              refreshToken: data.session.refresh_token,
              expiresAt: data.session.expires_at,
              savedAt: Date.now(),
            });
            void hydrateFromCache(data.session.user.id);
            return {};
          }

          if (signInErr) {
            const { error: schemaCheckErr } = await supabase.rpc(
              'verify_room_code',
              { code_input: 'CSE-SEM3-2026' }
            );
            if (isSchemaMissingError(schemaCheckErr)) {
              return reportActionError(
                'Server Setup Required',
                'Database tables and the admin account have not been initialized yet.',
                'SCHEMA_NOT_DEPLOYED',
                silent
              );
            }
          }

          return reportActionError(
            'Admin Login Failed',
            signInErr ??
              'Admin account is not initialized yet.',
            'Admin sign in failed.',
            silent
          );
        } catch (err) {
          return reportActionError('Admin Login Failed', err, 'Sign in failed.', silent);
        }
      }

      try {
        const { data, error } = await supabase.auth.signInWithPassword({
          email: identifier.toLowerCase(),
          password,
        });
        if (error) {
          return reportActionError('Sign In Failed', error, 'Sign in failed.', silent);
        }
        if (data.session) {
          explicitSignOutRef.current = false;
          triggerSuccessHaptic();
          setSession(data.session);
          setIsAuthenticated(true);
          void writeAuthVaultRecord({
            userId: data.session.user.id,
            email: data.session.user.email || identifier.toLowerCase(),
            password,
            accessToken: data.session.access_token,
            refreshToken: data.session.refresh_token,
            expiresAt: data.session.expires_at,
            savedAt: Date.now(),
          });
          void hydrateFromCache(data.session.user.id);
          return {};
        }
        return reportActionError(
          'Sign In Failed',
          'Could not establish an active session. Please try again.',
          'Sign in failed.',
          silent
        );
      } catch (err) {
        return reportActionError('Sign In Failed', err, 'Sign in failed.', silent);
      }
    },
    [hydrateFromCache, reportActionError]
  );

  const resetPasswordForEmail = useCallback(
    async (email: string): Promise<{ error?: string }> => {
      const cleanEmail = email.trim().toLowerCase();
      if (!isSupabaseConfigured) {
        return { error: 'Cloud authentication service is unavailable.' };
      }
      if (!isDeviceOnline()) {
        return { error: 'Internet connection is required to reset your password.' };
      }
      if (cleanEmail === 'maxpain') {
        return {
          error: 'Enter the full admin email address rather than the username shortcut.',
        };
      }
      if (!cleanEmail || !cleanEmail.includes('@')) {
        return { error: 'Enter a valid university email address.' };
      }
      try {
        const redirectTo = ExpoLinking.createURL('/login');
        const { error } = await supabase.auth.resetPasswordForEmail(cleanEmail, {
          redirectTo,
        });
        if (error) {
          return reportActionError(
            'Password Reset Failed',
            error,
            'Could not send password reset email.',
            true
          );
        }
        triggerSuccessHaptic();
        return {};
      } catch (err) {
        return reportActionError(
          'Password Reset Failed',
          err,
          'Could not send password reset email.',
          true
        );
      }
    },
    [reportActionError]
  );

  const signUpWithEmail = useCallback(
    async (
      input: {
        email: string;
        password: string;
        fullName: string;
        rollNumber: string;
        roomCode: string;
      },
      options?: { silent?: boolean }
    ): Promise<{ error?: string; needsEmailConfirm?: boolean }> => {
      const silent = Boolean(options?.silent);
      if (!isSupabaseConfigured) {
        return reportActionError(
          'Service Unavailable',
          'Cloud registration service is unavailable.',
          'Service unavailable.',
          silent
        );
      }
      if (!isDeviceOnline()) {
        return reportActionError(
          'No Internet Connection',
          'Internet connection is required to register.',
          'No internet connection.',
          silent
        );
      }

      const matchedRoom = await verifyRoomCode(input.roomCode);
      if (!matchedRoom) {
        return reportActionError(
          'Invalid Secret Room Code',
          'Invalid secret room code. Ask your Admin for the active class room ID.',
          'Invalid secret room code.',
          silent
        );
      }

      const normalizedEmail = input.email.trim().toLowerCase();
      const cleanName = input.fullName.trim().toUpperCase();
      const cleanRoll = input.rollNumber.trim().toUpperCase();
      if (!cleanRoll) {
        return reportActionError(
          'Missing Roll Number',
          'Please enter your roll number.',
          'Please enter your roll number.',
          silent
        );
      }

      try {
        // Use zero-email Postgres RPC first so registration never hits Supabase SMTP rate limits
        const { error: rpcErr } = await supabase.rpc(
          'register_with_room_code',
          {
            room_code_input: matchedRoom.secretCode,
            email_input: normalizedEmail,
            password_input: input.password,
            full_name_input: cleanName,
            roll_number_input: cleanRoll,
          }
        );

        if (!rpcErr) {
          const { data: loginData, error: loginErr } =
            await supabase.auth.signInWithPassword({
              email: normalizedEmail,
              password: input.password,
            });
          if (loginErr || !loginData.session) {
            return reportActionError(
              'Registration Sign-In Failed',
              loginErr ?? 'Account created, but automatic sign-in failed.',
              'Account created, please sign in.',
              silent
            );
          }
          explicitSignOutRef.current = false;
          triggerSuccessHaptic();
          setSession(loginData.session);
          setIsAuthenticated(true);
          void writeAuthVaultRecord({
            userId: loginData.session.user.id,
            email: loginData.session.user.email || normalizedEmail,
            password: input.password,
            accessToken: loginData.session.access_token,
            refreshToken: loginData.session.refresh_token,
            expiresAt: loginData.session.expires_at,
            savedAt: Date.now(),
          });
          showToast(`Joined ${matchedRoom.roomName}.`);
          return {};
        }

        if (!isSchemaMissingError(rpcErr)) {
          return reportActionError(
            'Registration Failed',
            rpcErr,
            'Registration failed.',
            silent
          );
        }

        // Fallback if schema hasn't added register_with_room_code yet
        const { data, error } = await supabase.auth.signUp({
          email: normalizedEmail,
          password: input.password,
          options: {
            data: {
              full_name: cleanName,
              roll_number: cleanRoll,
              room_code: matchedRoom.secretCode,
              room_id: matchedRoom.id,
              role: 'student',
            },
          },
        });

        if (error) {
          return reportActionError(
            'Registration Failed',
            error,
            'Registration failed.',
            silent
          );
        }

        triggerSuccessHaptic();
        if (!data.session) {
          showSuccessPopup(
            'Account Created',
            `Registered in "${matchedRoom.roomName}". Confirm your email in your inbox, then sign in.`,
            'SAVED'
          );
          return { needsEmailConfirm: true };
        }

        explicitSignOutRef.current = false;
        setSession(data.session);
        setIsAuthenticated(true);
        void writeAuthVaultRecord({
          userId: data.session.user.id,
          email: data.session.user.email || normalizedEmail,
          password: input.password,
          accessToken: data.session.access_token,
          refreshToken: data.session.refresh_token,
          expiresAt: data.session.expires_at,
          savedAt: Date.now(),
        });
        showToast(`Joined ${matchedRoom.roomName}.`);
        return {};
      } catch (err) {
        return reportActionError(
          'Registration Failed',
          err,
          'Registration failed.',
          silent
        );
      }
    },
    [reportActionError, showSuccessPopup, showToast, verifyRoomCode]
  );

  const signOut = useCallback(async () => {
    triggerSelectionHaptic();
    explicitSignOutRef.current = true;
    const prevUserId =
      session?.user?.id ??
      (profile.id !== 'default-profile' ? profile.id : undefined);
    const activeRoomId = profile.roomId;
    sessionRef.current = null;
    await Promise.all([
      clearAuthVaultRecord().catch(() => {}),
      clearLastActiveUserId().catch(() => {}),
      clearCachedAppState(prevUserId).catch(() => {}),
      clearBackgroundSyncState().catch(() => {}),
    ]);
    if (isSupabaseConfigured) {
      if (session && isDeviceOnline()) {
        try {
          await touchMemberPresenceRemote(activeRoomId).catch(() => {});
          await supabase.auth.signOut();
        } catch (err) {
          await supabase.auth.signOut({ scope: 'local' }).catch(() => {});
          const { message, code } = extractErrorInfo(
            err,
            'Signed out locally; remote sign-out encountered an issue.'
          );
          showErrorPopup('Sign Out Warning', message, code);
        }
      } else {
        await supabase.auth.signOut({ scope: 'local' }).catch(() => {});
      }
    }
    setSession(null);
    setIsAuthenticated(false);
    clearSessionData();
    await Promise.all([
      clearAuthVaultRecord().catch(() => {}),
      clearLastActiveUserId().catch(() => {}),
      clearCachedAppState(prevUserId).catch(() => {}),
      clearBackgroundSyncState().catch(() => {}),
    ]);
    unregisterBackgroundSyncAsync().catch(() => {});
    setSyncStatus('local');
    setSyncMessage('Sign in to sync');
  }, [clearSessionData, profile.id, profile.roomId, session, showErrorPopup]);

  // Admin-only room, subject & participant management (synced directly with Supabase)
  const createRoom = useCallback(
    async (input: {
      roomName: string;
      semesterBadge: string;
      secretCode: string;
    }): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can create class rooms.',
          'Access denied.'
        );
      }
      const cleanCode = input.secretCode.trim().toUpperCase();
      if (!cleanCode || !input.roomName.trim()) {
        return reportActionError(
          'Missing Room Details',
          'Room name and secret room code are required.',
          'Room name and secret room code are required.'
        );
      }
      if (rooms.some((r) => r.secretCode.toUpperCase() === cleanCode)) {
        return reportActionError(
          'Duplicate Room Code',
          'That secret room code already exists.',
          'That secret room code already exists.'
        );
      }

      const check = requireSupabaseOnlineSession('Create Room Failed');
      if ('error' in check) return check;

      try {
        const created = await createRoomRemote({
          roomName: input.roomName,
          semesterBadge: input.semesterBadge,
          secretCode: cleanCode,
          userId: check.user.id,
        });
        setRooms((prev) => [created, ...prev]);
        showSuccessPopup(
          'Room Created',
          `Class room "${created.roomName}" (${created.secretCode}) has been saved.`,
          'SAVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Create Room Failed',
          err,
          'Failed to create room.'
        );
      }
    },
    [
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      rooms,
      showSuccessPopup,
    ]
  );

  const updateRoomCode = useCallback(
    async (
      roomId: string,
      nextSecretCode: string,
      nextRoomName?: string
    ): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can edit room IDs.',
          'Access denied.'
        );
      }
      const cleanCode = nextSecretCode.trim().toUpperCase();
      if (!cleanCode) {
        return reportActionError(
          'Invalid Room Code',
          'Secret room code cannot be empty.',
          'Secret room code cannot be empty.'
        );
      }

      const check = requireSupabaseOnlineSession('Update Room Failed');
      if ('error' in check) return check;

      try {
        await updateRoomCodeRemote(roomId, cleanCode, nextRoomName);
        const cleanRoomName = nextRoomName?.trim();
        setRooms((prev) =>
          prev.map((r) =>
            r.id === roomId
              ? {
                  ...r,
                  secretCode: cleanCode,
                  roomName: cleanRoomName || r.roomName,
                }
              : r
          )
        );
        setRoomMembers((prev) =>
          prev.map((m) =>
            m.roomId === roomId
              ? {
                  ...m,
                  roomCode: cleanCode,
                  roomName: cleanRoomName || m.roomName,
                }
              : m
          )
        );
        setProfile((prev) =>
          prev.roomId === roomId
            ? {
                ...prev,
                roomCode: cleanCode,
                roomName: cleanRoomName || prev.roomName,
              }
            : prev
        );
        showSuccessPopup(
          'Room Updated',
          `Room code updated to "${cleanCode}".`,
          'UPDATED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Update Room Failed',
          err,
          'Failed to update room code.'
        );
      }
    },
    [reportActionError, requireSupabaseOnlineSession, role, showSuccessPopup]
  );

  const updateParticipantRole = useCallback(
    async (
      participantId: string,
      nextRole: UserRole
    ): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can manage participant roles.',
          'Access denied.'
        );
      }

      const check = requireSupabaseOnlineSession('Role Update Failed');
      if ('error' in check) return check;

      try {
        await updateParticipantRoleRemote(participantId, nextRole);
        setParticipants((prev) =>
          prev.map((p) =>
            p.id === participantId ? { ...p, role: nextRole } : p
          )
        );
        setRoomMembers((prev) =>
          prev.map((m) =>
            m.id === participantId ? { ...m, role: nextRole } : m
          )
        );
        showSuccessPopup(
          'Participant Role Updated',
          `Role updated to "${nextRole === 'cr_faculty' ? 'CR' : 'Student'}".`,
          'UPDATED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Role Update Failed',
          err,
          'Failed to update participant.'
        );
      }
    },
    [reportActionError, requireSupabaseOnlineSession, role, showSuccessPopup]
  );

  const assignParticipantRoom = useCallback(
    async (
      participantId: string,
      roomId: string
    ): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can assign participants to rooms.',
          'Access denied.'
        );
      }

      const targetRoom = rooms.find((r) => r.id === roomId);
      if (!targetRoom) {
        return reportActionError(
          'Room Not Found',
          'Selected class room does not exist.',
          'Class room not found.'
        );
      }

      const check = requireSupabaseOnlineSession('Assign Room Failed');
      if ('error' in check) return check;

      try {
        const roomSubjectNames = subjects
          .filter((s) => s.roomId === targetRoom.id)
          .map((s) => s.subject);
        await assignParticipantRoomRemote(
          participantId,
          targetRoom,
          roomSubjectNames
        );
        setParticipants((prev) =>
          prev.map((p) =>
            p.id === participantId ? { ...p, roomId: targetRoom.id } : p
          )
        );
        setRoomMembers((prev) => {
          const movedParticipant = participants.find(
            (p) => p.id === participantId
          );
          if (targetRoom.id !== profile.roomId) {
            return prev.filter((m) => m.id !== participantId);
          }
          if (prev.some((m) => m.id === participantId)) {
            return prev.map((m) =>
              m.id === participantId
                ? {
                    ...m,
                    roomId: targetRoom.id,
                    roomName: targetRoom.roomName,
                    roomCode: targetRoom.secretCode,
                    semesterBadge: targetRoom.semesterBadge,
                  }
                : m
            );
          }
          if (!movedParticipant) return prev;
          return [
            ...prev,
            {
              id: movedParticipant.id,
              fullName: movedParticipant.fullName,
              rollNumber: movedParticipant.rollNumber,
              role: movedParticipant.role,
              roomId: targetRoom.id,
              roomName: targetRoom.roomName,
              roomCode: targetRoom.secretCode,
              semesterBadge: targetRoom.semesterBadge,
            },
          ];
        });
        if (participantId === profile.id) {
          setProfile((prev) => ({
            ...prev,
            roomId: targetRoom.id,
            roomName: targetRoom.roomName,
            roomCode: targetRoom.secretCode,
            semesterBadge: targetRoom.semesterBadge,
          }));
        }
        showSuccessPopup(
          'Participant Assigned',
          `Assigned user to "${targetRoom.roomName}".`,
          'UPDATED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Assign Room Failed',
          err,
          'Failed to assign participant to room.'
        );
      }
    },
    [
      participants,
      profile.id,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      rooms,
      showSuccessPopup,
      subjects,
    ]
  );

  const updateParticipantDetails = useCallback(
    async (
      participantId: string,
      input: {
        fullName: string;
        rollNumber: string;
        email: string;
        password?: string;
        roomId?: string;
        role?: UserRole;
      }
    ): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can edit user accounts.',
          'Access denied.'
        );
      }

      const cleanName = input.fullName.trim();
      const cleanRoll = input.rollNumber.trim();
      const cleanEmail = input.email.trim().toLowerCase();
      const cleanPass = input.password?.trim() ?? '';

      if (!cleanName || !cleanRoll || !cleanEmail || !cleanEmail.includes('@')) {
        return reportActionError(
          'Invalid User Details',
          'Full name, registration number, and a valid email are required.',
          'Invalid user details.'
        );
      }
      if (cleanPass && cleanPass.length < 6) {
        return reportActionError(
          'Weak Password',
          'New password must be at least 6 characters long.',
          'Weak password.'
        );
      }

      const check = requireSupabaseOnlineSession('Update User Failed');
      if ('error' in check) return check;

      try {
        await adminUpdateUserDetailsRemote({
          participantId,
          fullName: cleanName,
          rollNumber: cleanRoll,
          email: cleanEmail,
          password: cleanPass || undefined,
          roomId: input.roomId || undefined,
          role: input.role,
        });
        setParticipants((prev) =>
          prev.map((p) =>
            p.id === participantId
              ? {
                  ...p,
                  fullName: cleanName,
                  rollNumber: cleanRoll,
                  email: cleanEmail,
                  roomId: input.roomId ?? '',
                  role:
                    p.role === 'admin'
                      ? 'admin'
                      : input.role ?? p.role,
                }
              : p
          )
        );
        const matchedRoom = input.roomId
          ? rooms.find((r) => r.id === input.roomId)
          : undefined;
        setRoomMembers((prev) => {
          if ((input.roomId ?? '') !== (profile.roomId ?? '')) {
            return prev.filter((m) => m.id !== participantId);
          }
          const existing = prev.find((m) => m.id === participantId);
          const nextRole =
            existing?.role === 'admin'
              ? 'admin'
              : input.role ?? existing?.role ?? 'student';
          if (existing) {
            return prev.map((m) =>
              m.id === participantId
                ? {
                    ...m,
                    fullName: cleanName,
                    rollNumber: cleanRoll,
                    roomId: input.roomId ?? '',
                    roomName: matchedRoom?.roomName,
                    roomCode: matchedRoom?.secretCode,
                    semesterBadge: matchedRoom?.semesterBadge,
                    role: nextRole,
                  }
                : m
            );
          }
          if (!profile.roomId) return prev;
          return [
            ...prev,
            {
              id: participantId,
              fullName: cleanName,
              rollNumber: cleanRoll,
              role: nextRole,
              roomId: input.roomId ?? '',
              roomName: matchedRoom?.roomName,
              roomCode: matchedRoom?.secretCode,
              semesterBadge: matchedRoom?.semesterBadge,
            },
          ];
        });
        if (participantId === profile.id) {
          setProfile((prev) => ({
            ...prev,
            fullName: cleanName,
            rollNumber: cleanRoll,
            email: cleanEmail,
            roomId: input.roomId || undefined,
            roomName: matchedRoom?.roomName,
            roomCode: matchedRoom?.secretCode,
            semesterBadge: matchedRoom?.semesterBadge ?? prev.semesterBadge,
          }));
        }
        showSuccessPopup(
          'User Updated',
          cleanPass
            ? `Updated details and password for ${cleanName}.`
            : `Updated details for ${cleanName}.`,
          'UPDATED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Update User Failed',
          err,
          'Failed to update user details.'
        );
      }
    },
    [
      profile.id,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      rooms,
      showSuccessPopup,
    ]
  );

  const removeParticipant = useCallback(
    async (participantId: string): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can delete users.',
          'Access denied.'
        );
      }

      const check = requireSupabaseOnlineSession('Delete User Failed');
      if ('error' in check) return check;

      try {
        await deleteUserAccountRemote(participantId);
        setParticipants((prev) => prev.filter((p) => p.id !== participantId));
        setRoomMembers((prev) => prev.filter((m) => m.id !== participantId));
        showSuccessPopup(
          'User Deleted',
          'User account and profile were permanently removed from the database.',
          'REMOVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Delete User Failed',
          err,
          'Failed to delete user.'
        );
      }
    },
    [reportActionError, requireSupabaseOnlineSession, role, showSuccessPopup]
  );

  const addSubject = useCallback(
    async (input: {
      subject: string;
      code: string;
      shortLabel: string;
      instructor: string;
      roomId?: string;
    }): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can add subjects.',
          'Access denied.'
        );
      }
      const targetRoomId = input.roomId || profile.roomId || rooms[0]?.id;
      const cleanName = input.subject.trim();
      const cleanCode = input.code.trim().toUpperCase();
      if (!cleanName || !cleanCode) {
        return reportActionError(
          'Missing Subject Details',
          'Subject name and course code are required.',
          'Subject name and course code are required.'
        );
      }
      if (!targetRoomId) {
        return reportActionError(
          'No Class Room Selected',
          'Create or select a class room before adding subjects.',
          'Class room required.'
        );
      }
      if (
        subjects.some(
          (s) =>
            (s.roomId || rooms[0]?.id) === targetRoomId &&
            (s.subject.toLowerCase() === cleanName.toLowerCase() ||
              s.code.toUpperCase() === cleanCode)
        )
      ) {
        return reportActionError(
          'Duplicate Subject',
          'A subject with that name or code already exists in this room.',
          'A subject with that name or code already exists in this room.'
        );
      }

      const check = requireSupabaseOnlineSession('Add Subject Failed');
      if ('error' in check) return check;

      try {
        const created = await createSubjectRemote({
          roomId: targetRoomId,
          subject: cleanName,
          code: cleanCode,
          shortLabel: input.shortLabel,
          instructor: input.instructor,
          userId: check.user.id,
        });
        setSubjects((prev) => [...prev, created]);
        const nextAlerts = { ...courseAlerts, [created.code]: true };
        setCourseAlerts(nextAlerts);
        updateProfileField(check.user.id, { course_alerts: nextAlerts }).catch(
          () => {}
        );
        showSuccessPopup(
          'Subject Added',
          `"${created.subject}" (${created.code}) has been saved.`,
          'SAVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Add Subject Failed',
          err,
          'Failed to add subject.'
        );
      }
    },
    [
      courseAlerts,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      rooms,
      showSuccessPopup,
      subjects,
    ]
  );

  const updateSubject = useCallback(
    async (
      subjectIdOrCode: string,
      input: {
        subject: string;
        code: string;
        shortLabel: string;
        instructor: string;
      }
    ): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can edit subjects.',
          'Access denied.'
        );
      }
      const cleanName = input.subject.trim();
      const cleanCode = input.code.trim().toUpperCase();
      if (!cleanName || !cleanCode) {
        return reportActionError(
          'Invalid Subject',
          'Subject name and course code cannot be empty.',
          'Subject name and course code cannot be empty.'
        );
      }

      const existing = subjects.find(
        (s) => s.id === subjectIdOrCode || s.code === subjectIdOrCode
      );
      if (!existing || !existing.id) {
        return reportActionError(
          'Subject Not Found',
          'Subject not found.',
          'Subject not found.'
        );
      }

      const check = requireSupabaseOnlineSession('Update Subject Failed');
      if ('error' in check) return check;

      try {
        await updateSubjectRemote(existing.id, {
          subject: cleanName,
          code: cleanCode,
          shortLabel: input.shortLabel,
          instructor: input.instructor,
        });
        const prevSubjectName = existing.subject;
        const prevCode = existing.code;

        setSubjects((prev) =>
          prev.map((s) =>
            s === existing
              ? {
                  ...s,
                  subject: cleanName,
                  code: cleanCode,
                  shortLabel: input.shortLabel.trim() || cleanName,
                  instructor: input.instructor.trim() || s.instructor,
                }
              : s
          )
        );
        setDeadlines((prev) =>
          prev.map((d) =>
            d.subject === prevSubjectName || d.courseCode === prevCode
              ? { ...d, subject: cleanName, courseCode: cleanCode }
              : d
          )
        );
        setAssets((prev) =>
          prev.map((a) =>
            a.subject === prevSubjectName || a.courseCode === prevCode
              ? { ...a, subject: cleanName, courseCode: cleanCode }
              : a
          )
        );

        showSuccessPopup(
          'Subject Updated',
          `"${cleanName}" (${cleanCode}) has been updated.`,
          'UPDATED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Update Subject Failed',
          err,
          'Failed to update subject.'
        );
      }
    },
    [
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      showSuccessPopup,
      subjects,
    ]
  );

  const deleteDeadline = useCallback(
    async (deadlineId: string): Promise<{ error?: string }> => {
      if (!canPublish) {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins or CR can delete deadlines.',
          'Access denied.'
        );
      }

      const target = deadlines.find((d) => d.id === deadlineId);
      if (
        role === 'cr_faculty' &&
        (!target?.roomId || target.roomId !== profile.roomId)
      ) {
        return reportActionError(
          'Access Denied',
          'CR can only delete deadlines inside their own class room.',
          'Access denied.'
        );
      }

      const check = requireSupabaseOnlineSession('Delete Deadline Failed');
      if ('error' in check) return check;

      try {
        await deleteDeadlineRemote(deadlineId);
        setDeadlines((prev) => prev.filter((d) => d.id !== deadlineId));
        showSuccessPopup(
          'Deadline Deleted',
          'Deadline has been removed.',
          'REMOVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Delete Deadline Failed',
          err,
          'Failed to delete deadline.'
        );
      }
    },
    [
      canPublish,
      deadlines,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      showSuccessPopup,
    ]
  );

  const deleteAsset = useCallback(
    async (assetId: string): Promise<{ error?: string }> => {
      if (!canPublish) {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins or CR can delete assets.',
          'Access denied.'
        );
      }

      const target = assets.find((a) => a.id === assetId);
      if (
        role === 'cr_faculty' &&
        (!target?.roomId || target.roomId !== profile.roomId)
      ) {
        return reportActionError(
          'Access Denied',
          'CR can only delete assets inside their own class room.',
          'Access denied.'
        );
      }

      const check = requireSupabaseOnlineSession('Delete Asset Failed');
      if ('error' in check) return check;

      try {
        await deleteAssetRemote(assetId, target?.storagePath);
        await removeCachedAssetFile(assetId);
        setAssets((prev) => prev.filter((a) => a.id !== assetId));
        if (previewAssetId === assetId) {
          setPreviewAssetId(null);
        }
        showSuccessPopup(
          'Asset Deleted',
          'Course asset has been removed.',
          'REMOVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Delete Asset Failed',
          err,
          'Failed to delete asset.'
        );
      }
    },
    [
      assets,
      canPublish,
      previewAssetId,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      showSuccessPopup,
    ]
  );

  const deleteRoom = useCallback(
    async (roomId: string): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can delete class rooms.',
          'Access denied.'
        );
      }
      if (rooms.length <= 1) {
        return reportActionError(
          'Cannot Delete Last Room',
          'Keep at least one active class room.',
          'Keep at least one active class room.'
        );
      }

      const check = requireSupabaseOnlineSession('Delete Room Failed');
      if ('error' in check) return check;

      try {
        await deleteRoomRemote(roomId);
        setRooms((prev) => prev.filter((r) => r.id !== roomId));
        setSubjects((prev) => prev.filter((s) => s.roomId !== roomId));
        showSuccessPopup(
          'Room Deleted',
          'Class room has been removed.',
          'REMOVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Delete Room Failed',
          err,
          'Failed to delete room.'
        );
      }
    },
    [
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      rooms.length,
      showSuccessPopup,
    ]
  );

  const deleteSubject = useCallback(
    async (subjectIdOrCode: string): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Access denied: Only Admins can delete subjects.',
          'Access denied.'
        );
      }
      const existing = subjects.find(
        (s) => s.id === subjectIdOrCode || s.code === subjectIdOrCode
      );
      if (!existing || !existing.id) {
        return reportActionError(
          'Subject Not Found',
          'Subject not found.',
          'Subject not found.'
        );
      }

      const check = requireSupabaseOnlineSession('Delete Subject Failed');
      if ('error' in check) return check;

      try {
        await deleteSubjectRemote(existing.id);
        setSubjects((prev) => prev.filter((s) => s !== existing));
        showSuccessPopup(
          'Subject Deleted',
          `"${existing.subject}" has been deleted.`,
          'REMOVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Delete Subject Failed',
          err,
          'Failed to delete subject.'
        );
      }
    },
    [
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      showSuccessPopup,
      subjects,
    ]
  );

  const dismissPatchUpdate = useCallback(
    (persistDismissal = true) => {
      if (pendingApkUpdate) {
        return;
      }
      if (persistDismissal && activePatchUpdate?.id) {
        setDismissedUpdateId(activePatchUpdate.id).catch(() => {});
      }
      setActivePatchUpdate(null);
    },
    [activePatchUpdate, pendingApkUpdate]
  );

  const openPatchUpdate = useCallback((update: AppPatchUpdate) => {
    setActivePatchUpdate(update);
  }, []);

  const publishAppUpdate = useCallback(
    async (input: {
      versionLabel: string;
      title: string;
      message: string;
      downloadUrl: string;
    }): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Only Admins can publish app patch updates.',
          'Access denied.'
        );
      }
      if (!input.message.trim()) {
        return reportActionError(
          'Missing Details',
          'Enter patch release notes before notifying users.',
          'Release notes required.'
        );
      }
      const check = requireSupabaseOnlineSession('Publish Update Failed');
      if ('error' in check) return check;

      try {
        const created = await publishAppUpdateRemote({
          ...input,
          userId: check.user.id,
        });
        latestUpdateIdRef.current = created.id;
        setAppUpdates((prev) => [created, ...prev]);
        if (isRemoteUpdateNewer(created.versionLabel)) {
          sendAppUpdatePhoneAlert(created).catch(() => {});
        }
        showSuccessPopup(
          'Patch Update Sent',
          `Notified users about ${created.versionLabel} (${created.title}).`,
          'PUBLISHED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Publish Update Failed',
          err,
          'Failed to publish patch update.'
        );
      }
    },
    [reportActionError, requireSupabaseOnlineSession, role, showSuccessPopup]
  );

  const deleteAppUpdate = useCallback(
    async (updateId: string): Promise<{ error?: string }> => {
      if (role !== 'admin') {
        return reportActionError(
          'Access Denied',
          'Only Admins can delete app updates.',
          'Access denied.'
        );
      }
      const check = requireSupabaseOnlineSession('Delete Update Failed');
      if ('error' in check) return check;

      try {
        await deleteAppUpdateRemote(updateId);
        setAppUpdates((prev) => prev.filter((u) => u.id !== updateId));
        if (activePatchUpdate?.id === updateId) {
          setActivePatchUpdate(null);
        }
        showSuccessPopup(
          'Update Removed',
          'Patch update notice has been removed.',
          'REMOVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Delete Update Failed',
          err,
          'Failed to delete patch update.'
        );
      }
    },
    [
      activePatchUpdate?.id,
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      showSuccessPopup,
    ]
  );

  const dismissAdminPopup = useCallback(
    (persistDismissal = true) => {
      if (persistDismissal && activeAdminPopup?.id && session?.user?.id) {
        addDismissedPopupId(session.user.id, activeAdminPopup.id).catch(
          () => {}
        );
      }
      setActiveAdminPopup(null);
    },
    [activeAdminPopup?.id, session?.user?.id]
  );

  const previewAdminPopup = useCallback((popup: AdminPopupMessage) => {
    setActiveAdminPopup(popup);
  }, []);

  const publishAdminPopup = useCallback(
    async (input: {
      title: string;
      message: string;
      severity: AdminPopupSeverity;
      targetRoomId?: string;
      targetUserId?: string;
      actionLabel?: string;
      actionUrl?: string;
      imageUrl?: string;
      pickedImage?: PickedFilePayload;
    }): Promise<{ error?: string }> => {
      if (!canPublish) {
        return reportActionError(
          'Access Denied',
          'Only Admins or CR can send announcements.',
          'Access denied.'
        );
      }
      if (role === 'cr_faculty' && !profile.roomId) {
        return reportActionError(
          'Room Required',
          'Your account must be assigned to a class room to post announcements.',
          'Room required.'
        );
      }
      const effectiveTargetRoomId =
        role === 'cr_faculty' ? profile.roomId : input.targetRoomId;
      const effectiveTargetUserId =
        role === 'cr_faculty' ? undefined : input.targetUserId;
      if (!input.title.trim()) {
        return reportActionError(
          'Missing Title',
          'Enter a popup title before sending.',
          'Title required.'
        );
      }
      if (!input.message.trim()) {
        return reportActionError(
          'Missing Message',
          'Enter a message before sending the popup.',
          'Message required.'
        );
      }
      const check = requireSupabaseOnlineSession('Send Popup Failed');
      if ('error' in check) return check;

      try {
        const created = await createAdminPopupRemote({
          ...input,
          targetRoomId: effectiveTargetRoomId,
          targetUserId: effectiveTargetUserId,
          userId: check.user.id,
        });
        popupSnapshotRef.current.add(created.id);
        setAdminPopups((prev) => [created, ...prev]);
        if (effectiveTargetUserId !== check.user.id) {
          addDismissedPopupId(check.user.id, created.id).catch(() => {});
        } else {
          setActiveAdminPopup(created);
        }
        showSuccessPopup(
          'Announcement Sent',
          `"${created.title}" is now live${
            effectiveTargetRoomId ? ' for your class room.' : '.'
          }`,
          'SENT'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Send Popup Failed',
          err,
          'Failed to send announcement.'
        );
      }
    },
    [
      canPublish,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      showSuccessPopup,
    ]
  );

  const deleteAdminPopup = useCallback(
    async (
      popupId: string,
      source?: 'popups' | 'updates_fallback',
      imageStoragePath?: string
    ): Promise<{ error?: string }> => {
      if (!canPublish) {
        return reportActionError(
          'Access Denied',
          'Only Admins or CR can delete announcements.',
          'Access denied.'
        );
      }
      const existing = adminPopups.find((p) => p.id === popupId);
      if (
        role === 'cr_faculty' &&
        (!existing?.targetRoomId ||
          existing.targetRoomId !== profile.roomId ||
          Boolean(existing.targetUserId))
      ) {
        return reportActionError(
          'Access Denied',
          'CR can only delete announcements inside their own class room.',
          'Access denied.'
        );
      }
      const check = requireSupabaseOnlineSession('Delete Popup Failed');
      if ('error' in check) return check;

      try {
        await deleteAdminPopupRemote(popupId, source, imageStoragePath);
        setAdminPopups((prev) => prev.filter((p) => p.id !== popupId));
        if (activeAdminPopup?.id === popupId) {
          setActiveAdminPopup(null);
        }
        showSuccessPopup(
          'Announcement Removed',
          'Announcement has been removed.',
          'REMOVED'
        );
        return {};
      } catch (err: unknown) {
        return reportActionError(
          'Delete Popup Failed',
          err,
          'Failed to delete announcement.'
        );
      }
    },
    [
      activeAdminPopup?.id,
      adminPopups,
      canPublish,
      profile.roomId,
      reportActionError,
      requireSupabaseOnlineSession,
      role,
      showSuccessPopup,
    ]
  );

  const classSubjects = useMemo(
    () =>
      role === 'admin'
        ? subjects
        : subjects.filter(
            (s) => !s.roomId || !profile.roomId || s.roomId === profile.roomId
          ),
    [profile.roomId, role, subjects]
  );

  const value = useMemo<AppContextValue>(
    () => ({
      themeMode,
      setThemeMode,
      tokens,
      toggleTheme,
      fontPreset,
      fonts,
      setFontPreset,
      isOnline,
      customThemes,
      saveCustomTheme,
      resetCustomTheme,
      role,
      canPublish,
      setRole,
      searchQuery,
      setSearchQuery,
      isSearchOpen,
      toggleSearch,
      closeSearch,
      deadlines,
      toggleDeadlineComplete,
      addDeadline,
      updateDeadline,
      deleteDeadline,
      assets,
      addAsset,
      addAssetsBatch,
      updateAsset,
      deleteAsset,
      markAssetOfflineCached,
      courseAlerts,
      toggleCourseAlert,
      setAllCourseAlerts,
      reminderPrefs,
      toggleReminderPref,
      updateReminderPrefs,
      scheduledAlertCount,
      backgroundSyncActive,
      pendingCompletionCount,
      installedAppVersion,
      installedAppDisplayVersion,
      installedOtaPatchLabel,
      pendingApkUpdate,
      apkUpdateTarget,
      apkNeedsPermission,
      startApkUpdateInstall,
      installReadyApkNow,
      openApkInstallPermissionSettings,
      sendTestPhoneAlert,
      openBatteryWhitelistSettings,
      reliabilityStatus,
      reliabilityPromptVisible,
      checkingReliability,
      pushTokenRegistered,
      otaPatchReady,
      checkingOtaPatch,
      otaStage,
      otaProgress,
      otaError,
      otaTargetVersion,
      shouldShowUpdateScreen,
      isOtaPreviewMode,
      dismissUpdateScreen,
      checkForOtaPatch,
      applyOtaPatchNow,
      dismissOtaPatch,
      openReliabilityPrompt,
      refreshReliabilityStatus,
      requestBatteryAndAutoStartPermission,
      dismissReliabilityPrompt,
      isCreateSheetOpen,
      createTab,
      setCreateTab,
      openCreateSheet,
      closeCreateSheet,
      previewAsset,
      openPreviewAsset,
      closePreviewAsset,
      isAuthenticated,
      session,
      authReady,
      profile,
      syncStatus,
      syncMessage,
      activePopup: popupQueue[0] ?? null,
      popupQueueCount: popupQueue.length,
      showErrorPopup,
      showSuccessPopup,
      dismissPopup,
      activeToast,
      showToast,
      dismissToast,
      signInWithEmail,
      resetPasswordForEmail,
      signUpWithEmail,
      signOut,
      refreshRemoteData,
      rooms,
      subjects,
      classSubjects,
      participants,
      roomMembers,
      roomMembersUnavailable,
      onlineMemberIds,
      memberLastSeenMap,
      refreshRoomMembers,
      verifyRoomCode,
      createRoom,
      updateRoomCode,
      deleteRoom,
      addSubject,
      updateSubject,
      deleteSubject,
      updateParticipantRole,
      assignParticipantRoom,
      updateParticipantDetails,
      removeParticipant,
      appUpdates,
      activePatchUpdate,
      dismissPatchUpdate,
      openPatchUpdate,
      publishAppUpdate,
      deleteAppUpdate,
      adminPopups,
      activeAdminPopup,
      dismissAdminPopup,
      previewAdminPopup,
      publishAdminPopup,
      deleteAdminPopup,
    }),
    [
      themeMode,
      setThemeMode,
      tokens,
      toggleTheme,
      fontPreset,
      fonts,
      setFontPreset,
      isOnline,
      customThemes,
      saveCustomTheme,
      resetCustomTheme,
      role,
      canPublish,
      setRole,
      searchQuery,
      isSearchOpen,
      toggleSearch,
      closeSearch,
      deadlines,
      toggleDeadlineComplete,
      addDeadline,
      updateDeadline,
      deleteDeadline,
      assets,
      addAsset,
      addAssetsBatch,
      updateAsset,
      deleteAsset,
      markAssetOfflineCached,
      courseAlerts,
      toggleCourseAlert,
      setAllCourseAlerts,
      reminderPrefs,
      toggleReminderPref,
      updateReminderPrefs,
      scheduledAlertCount,
      backgroundSyncActive,
      pendingCompletionCount,
      installedAppVersion,
      installedAppDisplayVersion,
      installedOtaPatchLabel,
      pendingApkUpdate,
      apkUpdateTarget,
      apkNeedsPermission,
      startApkUpdateInstall,
      installReadyApkNow,
      openApkInstallPermissionSettings,
      sendTestPhoneAlert,
      openBatteryWhitelistSettings,
      reliabilityStatus,
      reliabilityPromptVisible,
      checkingReliability,
      pushTokenRegistered,
      otaPatchReady,
      checkingOtaPatch,
      otaStage,
      otaProgress,
      otaError,
      otaTargetVersion,
      shouldShowUpdateScreen,
      isOtaPreviewMode,
      dismissUpdateScreen,
      checkForOtaPatch,
      applyOtaPatchNow,
      dismissOtaPatch,
      openReliabilityPrompt,
      refreshReliabilityStatus,
      requestBatteryAndAutoStartPermission,
      dismissReliabilityPrompt,
      isCreateSheetOpen,
      createTab,
      openCreateSheet,
      closeCreateSheet,
      previewAsset,
      openPreviewAsset,
      closePreviewAsset,
      isAuthenticated,
      session,
      authReady,
      profile,
      syncStatus,
      syncMessage,
      popupQueue,
      showErrorPopup,
      showSuccessPopup,
      dismissPopup,
      activeToast,
      showToast,
      dismissToast,
      signInWithEmail,
      resetPasswordForEmail,
      signUpWithEmail,
      signOut,
      refreshRemoteData,
      rooms,
      subjects,
      classSubjects,
      participants,
      roomMembers,
      roomMembersUnavailable,
      onlineMemberIds,
      memberLastSeenMap,
      refreshRoomMembers,
      verifyRoomCode,
      createRoom,
      updateRoomCode,
      deleteRoom,
      addSubject,
      updateSubject,
      deleteSubject,
      updateParticipantRole,
      assignParticipantRoom,
      updateParticipantDetails,
      removeParticipant,
      appUpdates,
      activePatchUpdate,
      dismissPatchUpdate,
      openPatchUpdate,
      publishAppUpdate,
      deleteAppUpdate,
      adminPopups,
      activeAdminPopup,
      dismissAdminPopup,
      previewAdminPopup,
      publishAdminPopup,
      deleteAdminPopup,
    ]
  );

  const themeSliceValue = useMemo<ThemeSliceValue>(
    () => ({
      themeMode,
      tokens,
      fontPreset,
      fonts,
      customThemes,
    }),
    [customThemes, fontPreset, fonts, themeMode, tokens]
  );

  const uiOverlaySliceValue = useMemo<UiOverlaySliceValue>(
    () => ({
      activeToast,
      dismissToast,
      searchQuery,
      isSearchOpen,
      isCreateSheetOpen,
      createTab,
      previewAsset,
    }),
    [
      activeToast,
      createTab,
      dismissToast,
      isCreateSheetOpen,
      isSearchOpen,
      previewAsset,
      searchQuery,
    ]
  );

  return (
    <ThemeSliceContext.Provider value={themeSliceValue}>
      <NetworkSliceContext.Provider value={isOnline}>
        <UiOverlaySliceContext.Provider value={uiOverlaySliceValue}>
          <AppContext.Provider value={value}>{children}</AppContext.Provider>
        </UiOverlaySliceContext.Provider>
      </NetworkSliceContext.Provider>
    </ThemeSliceContext.Provider>
  );
}

export function useThemeState() {
  const ctx = useContext(ThemeSliceContext);
  if (!ctx) {
    throw new Error('useThemeState must be used inside AppProvider');
  }
  return ctx;
}

export function useNetworkStatus() {
  const ctx = useContext(NetworkSliceContext);
  if (ctx === undefined) {
    throw new Error('useNetworkStatus must be used inside AppProvider');
  }
  return ctx;
}

export function useUiOverlayState() {
  const ctx = useContext(UiOverlaySliceContext);
  if (!ctx) {
    throw new Error('useUiOverlayState must be used inside AppProvider');
  }
  return ctx;
}

export function useApp() {
  const ctx = useContext(AppContext);
  if (!ctx) {
    throw new Error('useApp must be used inside AppProvider');
  }
  return ctx;
}
