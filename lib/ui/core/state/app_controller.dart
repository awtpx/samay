import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../constants/mock_data.dart';
import '../../../data/services/academic_service.dart';
import '../../../data/services/apk_updater_service.dart';
import '../../../data/services/attendance_cache_service.dart';
import '../../../data/services/cache_service.dart';
import '../../../data/services/connectivity_service.dart';
import '../../../data/services/device_reliability_service.dart';
import '../../../data/services/home_widget_service.dart';
import '../../../data/services/notification_service.dart';
import '../../../data/services/offline_asset_service.dart';
import '../../../data/services/supabase_client_service.dart';
import '../../../domain/models/academic_models.dart';
import '../../../domain/models/attendance_models.dart';
import '../../../domain/models/timetable_models.dart';
import '../../../utils/app_version.dart';
import '../theme/app_fonts.dart';
import '../theme/app_tokens.dart';

enum SyncStatus { local, syncing, synced, error }

enum OtaUpdateStage {
  idle,
  checking,
  downloading,
  installing,
  applying,
  ready,
  upToDate,
  error,
}

class AppPopupItem {
  const AppPopupItem({
    required this.id,
    required this.isSuccess,
    required this.title,
    required this.message,
    this.code,
  });

  final String id;
  final bool isSuccess;
  final String title;
  final String message;
  final String? code;
}

class AppToastItem {
  const AppToastItem({
    required this.id,
    required this.isSuccess,
    required this.message,
  });

  final String id;
  final bool isSuccess;
  final String message;
}

class AppController extends ChangeNotifier {
  AppController({
    required AcademicService academicService,
    required CacheService cacheService,
    required AttendanceCacheService attendanceCacheService,
    required DeviceReliabilityService reliabilityService,
    required ApkUpdaterService apkUpdaterService,
    required NotificationService notificationService,
    required OfflineAssetService offlineAssetService,
    required ConnectivityService connectivityService,
    HomeWidgetService? homeWidgetService,
  }) : _academic = academicService,
       _cache = cacheService,
       attendanceCache = attendanceCacheService,
       _reliability = reliabilityService,
       apkUpdater = apkUpdaterService,
       notifications = notificationService,
       offlineAssets = offlineAssetService,
       connectivity = connectivityService,
       homeWidget = homeWidgetService ?? HomeWidgetService() {
    _connectivityListener = () {
      notifyListeners();
      if (connectivity.isOnline && isSignedIn) {
        unawaited(refreshRemoteData());
      }
    };
    connectivity.addListener(_connectivityListener);
  }

  final AcademicService _academic;
  final CacheService _cache;
  final AttendanceCacheService attendanceCache;
  final DeviceReliabilityService _reliability;
  final ApkUpdaterService apkUpdater;
  final NotificationService notifications;
  final OfflineAssetService offlineAssets;
  final ConnectivityService connectivity;
  final HomeWidgetService homeWidget;

  late final VoidCallback _connectivityListener;

  static const String _themeModeKey = 'academics-hub:theme-mode-v1';
  static const String _customThemesKey = 'samay_custom_themes_v1';
  static const String _timetableBatchKeyPrefix = 'samay_timetable_batch_v1_';
  static const String _timetableAlertKeyPrefix = 'samay_timetable_alerts_v1_';

  // Theme (defaults to OLED dark matching Samay's Stitch auth palette; Light preserved)
  AppThemeMode _themeMode = AppThemeMode.dark;
  AppThemeMode get themeMode => _themeMode;

  final Map<AppThemeMode, CustomThemePalette> _customThemes = {};
  Map<AppThemeMode, CustomThemePalette> get customThemes =>
      Map.unmodifiable(_customThemes);

  AppThemeTokens get tokens =>
      buildThemeTokens(_themeMode, _customThemes[_themeMode]);

  TextStyle fontStyle({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
    bool tabularNums = false,
    bool mono = false,
  }) => AppFontStyles.style(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color ?? tokens.inkPrimary,
    height: height,
    letterSpacing: letterSpacing,
    tabularNums: tabularNums,
    mono: mono,
  );

  // Auth & Session
  bool _authReady = false;
  bool get authReady => _authReady;

  bool _isAuthenticated = false;
  bool get isAuthenticated => _isAuthenticated;

  Session? _session;
  Session? get session => _session;
  bool get isSignedIn => _session != null || _isAuthenticated;

  UserProfileRecord _profile = UserProfileRecord.defaults;
  UserProfileRecord get profile => _profile;

  UserRole _role = UserRole.student;
  UserRole get role => _role;
  bool get canPublish => _role == UserRole.crFaculty || _role == UserRole.admin;

  @visibleForTesting
  void debugSetRoleForTest(UserRole nextRole) {
    _role = nextRole;
    notifyListeners();
  }

  @visibleForTesting
  void debugSetDeadlinesForTest(List<DeadlineItem> items) {
    _deadlines = items;
    notifyListeners();
  }

  // Data collections
  List<DeadlineItem> _deadlines = const [];
  List<DeadlineItem> get deadlines => _deadlines;

  List<AssetItem> _assets = const [];
  List<AssetItem> get assets => _assets;

  List<ClassRoom> _rooms = const [];
  List<ClassRoom> get rooms => _rooms;

  List<CourseInfo> _subjects = const [];
  List<CourseInfo> get subjects => _subjects;

  List<CourseInfo> get classSubjects {
    if (_subjects.isEmpty) return defaultCourses;
    if (_role == UserRole.admin || _profile.roomId == null) return _subjects;
    final filtered = _subjects
        .where((s) => s.roomId == null || s.roomId == _profile.roomId)
        .toList();
    return filtered.isNotEmpty ? filtered : _subjects;
  }

  List<RoomParticipant> _participants = const [];
  List<RoomParticipant> get participants => _participants;

  List<RoomMember> _roomMembers = const [];
  List<RoomMember> get roomMembers => _roomMembers;

  bool _roomMembersUnavailable = false;
  bool get roomMembersUnavailable => _roomMembersUnavailable;

  Map<String, String> _memberLastSeenMap = const {};
  Map<String, String> get memberLastSeenMap => _memberLastSeenMap;

  Set<String> _onlineMemberIds = const {};
  Set<String> get onlineMemberIds => _onlineMemberIds;

  // Direct Messages (1-on-1 Personal Chat)
  List<DmConversation> _dmConversations = const [];
  List<DmConversation> get dmConversations => _dmConversations;

  bool _dmSchemaReady = true;
  bool get dmSchemaReady => _dmSchemaReady;

  String? _activeDmConversationId;

  // Class Timetable (Per-Room Isolated: Dynamic Periods, Split Batches, Working Days)
  final Map<String, RoomTimetableMeta> _timetableMetaByRoom = {};
  final Map<String, List<TimetableSlot>> _timetableSlotsByRoom = {};

  String? get _activeStudentRoomId {
    final pid = _profile.roomId;
    if (pid != null && pid.trim().isNotEmpty) return pid;
    if (_rooms.isNotEmpty) return _rooms.first.id;
    return null;
  }

  RoomTimetableMeta? get timetableMeta => _activeStudentRoomId != null
      ? _timetableMetaByRoom[_activeStudentRoomId]
      : null;

  RoomTimetableMeta get effectiveTimetableMeta {
    final rid = _activeStudentRoomId ?? '';
    return effectiveTimetableMetaForRoom(rid);
  }

  List<TimetableSlot> get timetableSlots => _activeStudentRoomId != null
      ? (_timetableSlotsByRoom[_activeStudentRoomId] ?? const [])
      : const [];

  RoomTimetableMeta? timetableMetaForRoom(String roomId) =>
      _timetableMetaByRoom[roomId];

  RoomTimetableMeta effectiveTimetableMetaForRoom(String roomId) {
    final existing = _timetableMetaByRoom[roomId];
    if (existing != null) return existing;
    final room = _rooms.cast<ClassRoom?>().firstWhere(
      (r) => r?.id == roomId,
      orElse: () => null,
    );
    if (room != null) return RoomTimetableMeta.forRoom(room);
    return RoomTimetableMeta(roomId: roomId);
  }

  List<TimetableSlot> timetableSlotsForRoom(String roomId) =>
      _timetableSlotsByRoom[roomId] ?? const [];

  bool _timetableSchemaReady = true;
  bool get timetableSchemaReady => _timetableSchemaReady;

  String _preferredBatch = 'ALL';
  String get preferredBatch => _preferredBatch;

  bool _classReminderEnabled = false;
  bool get classReminderEnabled => _classReminderEnabled;

  AttendanceSnapshot? _cachedAttendanceSnapshot;
  AttendanceSnapshot? get cachedAttendanceSnapshot => _cachedAttendanceSnapshot;

  @visibleForTesting
  void debugSetTimetableForTest(
    RoomTimetableMeta meta,
    List<TimetableSlot> slots, {
    String preferredBatch = 'ALL',
  }) {
    final rid = meta.roomId.isNotEmpty
        ? meta.roomId
        : (_activeStudentRoomId ?? '');
    if (rid.isEmpty) {
      _profile = _profile.copyWith(roomId: 'room-default');
      _timetableMetaByRoom['room-default'] = meta.copyWith(
        roomId: 'room-default',
      );
      _timetableSlotsByRoom['room-default'] = slots;
    } else {
      if (_profile.roomId == null || _profile.roomId!.isEmpty) {
        _profile = _profile.copyWith(roomId: rid);
      }
      _timetableMetaByRoom[rid] = meta;
      _timetableSlotsByRoom[rid] = slots;
    }
    _preferredBatch = preferredBatch;
    notifyListeners();
  }

  int get dmUnreadCount {
    final uid = _session?.user.id ?? _profile.id;
    if (uid.isEmpty) return 0;
    return _dmConversations.where((c) => c.hasUnreadFor(uid)).length;
  }

  DmConversation? dmConversationForPeer(String peerId) {
    final uid = _session?.user.id ?? _profile.id;
    if (uid.isEmpty || peerId.isEmpty) return null;
    for (final c in _dmConversations) {
      if (c.peerIdFor(uid) == peerId) return c;
    }
    return null;
  }

  bool hasUnreadDmFromPeer(String peerId) {
    final uid = _session?.user.id ?? _profile.id;
    final conv = dmConversationForPeer(peerId);
    return conv != null && conv.hasUnreadFor(uid);
  }

  // Preferences
  Map<String, bool> _courseAlerts = const {};
  Map<String, bool> get courseAlerts => _courseAlerts;

  ReminderPrefs _reminderPrefs = ReminderPrefs.defaults;
  ReminderPrefs get reminderPrefs => _reminderPrefs;

  int _scheduledAlertCount = 0;
  int get scheduledAlertCount => _scheduledAlertCount;

  int _pendingCompletionCount = 0;
  int get pendingCompletionCount => _pendingCompletionCount;

  // Search & UI Overlays
  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  bool _isSearchOpen = false;
  bool get isSearchOpen => _isSearchOpen;

  bool _isCreateSheetOpen = false;
  bool get isCreateSheetOpen => _isCreateSheetOpen;

  String _createTab = 'deadline';
  String get createTab => _createTab;

  String? _previewAssetId;
  AssetItem? get previewAsset {
    if (_previewAssetId == null) return null;
    for (final a in _assets) {
      if (a.id == _previewAssetId) return a;
    }
    return null;
  }

  SyncStatus _syncStatus = SyncStatus.local;
  SyncStatus get syncStatus => _syncStatus;

  String? _syncMessage;
  String? get syncMessage => _syncMessage;

  // Popups & Toasts
  final List<AppPopupItem> _popupQueue = [];
  AppPopupItem? get activePopup =>
      _popupQueue.isNotEmpty ? _popupQueue.first : null;
  int get popupQueueCount => _popupQueue.length;

  AppToastItem? _activeToast;
  AppToastItem? get activeToast => _activeToast;
  Timer? _toastTimer;

  // App Updates & Broadcasts
  String _installedAppVersion = fallbackAppVersion;
  String get installedAppVersion => _installedAppVersion;
  int _installedBuildCode = fallbackBuildCode;
  int get installedBuildCode => _installedBuildCode;
  String get installedAppDisplayVersion => _installedAppVersion;

  List<AppPatchUpdate> _appUpdates = const [];
  List<AppPatchUpdate> get appUpdates => _appUpdates;

  AppPatchUpdate? _activePatchUpdate;
  AppPatchUpdate? get activePatchUpdate => _activePatchUpdate;

  AppPatchUpdate? _pendingApkUpdate;
  AppPatchUpdate? get pendingApkUpdate => _pendingApkUpdate;

  AppPatchUpdate? _apkUpdateTarget;
  AppPatchUpdate? get apkUpdateTarget => _apkUpdateTarget;

  String? _apkDownloadedFilePath;
  bool _apkNeedsPermission = false;
  bool get apkNeedsPermission => _apkNeedsPermission;
  bool _waitingInstallPermissionResume = false;
  bool get waitingInstallPermissionResume => _waitingInstallPermissionResume;
  DateTime? _lastBgUpdateCheckAt;
  bool _bgUpdateCheckInFlight = false;
  Timer? _bgUpdateTimer;

  OtaUpdateStage _otaStage = OtaUpdateStage.idle;
  OtaUpdateStage get otaStage => _otaStage;
  double _otaProgress = 0;
  double get otaProgress => _otaProgress;
  String? _otaError;
  String? get otaError => _otaError;
  String? _otaTargetVersion;
  String? get otaTargetVersion => _otaTargetVersion;
  bool _shouldShowUpdateScreen = false;
  bool get shouldShowUpdateScreen => _shouldShowUpdateScreen;

  List<AdminPopupMessage> _adminPopups = const [];
  List<AdminPopupMessage> get adminPopups => _adminPopups;

  AdminPopupMessage? _activeAdminPopup;
  AdminPopupMessage? get activeAdminPopup => _activeAdminPopup;

  // Reliability
  ReliabilityPermissionStatus? _reliabilityStatus;
  ReliabilityPermissionStatus? get reliabilityStatus => _reliabilityStatus;
  bool _reliabilityPromptVisible = false;
  bool get reliabilityPromptVisible => _reliabilityPromptVisible;
  bool _checkingReliability = false;
  bool get checkingReliability => _checkingReliability;
  bool _pushTokenRegistered = false;
  bool get pushTokenRegistered => _pushTokenRegistered;
  String? _lastRegisteredPushSignature;
  bool _hasCompletedRemoteSyncOnce = false;
  Set<String> _seenDeadlineIds = <String>{};
  Map<String, int> _seenDmAtByConv = <String, int>{};
  bool _activeRoomChat = false;

  bool get isOnline => connectivity.isOnline;

  StreamSubscription<AuthState>? _authSub;
  RealtimeChannel? _realtimeChannel;
  Timer? _presenceTimer;
  Timer? _expiryPruneTimer;
  bool _syncInFlight = false;
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    await _loadThemePrefs();
    await _loadPackageVersion();
    await notifications.initialize();
    await notifications.bindFirebaseMessaging(
      activeDmConversationIdProvider: () => _activeDmConversationId,
      onForegroundData: (data) {
        final kind = (data['kind']?.toString() ?? '').trim();
        final table = (data['table']?.toString() ?? '').trim();
        if (kind == 'dm-message' || table == 'dm_messages') {
          unawaited(refreshDmConversations());
        } else {
          unawaited(refreshRemoteData());
        }
      },
      onTokenRefresh: (token) {
        final uid = _session?.user.id;
        if (uid != null && token.isNotEmpty) {
          unawaited(_registerPushTokenIfPossible(uid, tokenOverride: token));
        }
      },
      onTapRoute: (_) => notifyListeners(),
    );

    final client = SupabaseClientService.client;
    _authSub = client.auth.onAuthStateChange.listen((data) {
      unawaited(_handleAuthChange(data.event, data.session));
    }, onError: (_) {});

    final currentSession = client.auth.currentSession;
    if (currentSession != null) {
      _session = currentSession;
      _isAuthenticated = true;
      await _hydrateCachedState(currentSession.user.id);
      _authReady = true;
      notifyListeners();
      unawaited(refreshRemoteData());
      _setupRealtime();
      _startPeriodicTimers();
    } else {
      final lastUid = await _cache.readLastActiveUserId();
      final vault = await _cache.readAuthVaultRecord();
      if (lastUid != null && vault != null && vault.userId == lastUid) {
        await _hydrateCachedState(lastUid);
        if (vault.password != null && vault.password!.isNotEmpty) {
          try {
            final res = await client.auth.signInWithPassword(
              email: vault.email,
              password: vault.password!,
            );
            _session = res.session;
            _isAuthenticated = res.session != null;
          } catch (_) {
            // Keep cached offline view if network unavailable
            _isAuthenticated = !connectivity.isOnline;
          }
        }
      }
      _authReady = true;
      notifyListeners();
      if (_session != null) {
        unawaited(refreshRemoteData());
        _setupRealtime();
        _startPeriodicTimers();
      }
    }

    if (!kIsWeb) {
      unawaited(checkForUpdatesInBackground(force: true));
      _bgUpdateTimer?.cancel();
      _bgUpdateTimer = Timer.periodic(const Duration(minutes: 15), (_) {
        unawaited(checkForUpdatesInBackground());
      });
    }
  }

  Future<void> _loadPackageVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.trim().isNotEmpty) {
        _installedAppVersion = info.version.trim();
      }
      _installedBuildCode =
          int.tryParse(info.buildNumber.trim()) ?? fallbackBuildCode;
    } catch (_) {}
  }

  Future<void> _loadThemePrefs() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final savedMode = sp.getString(_themeModeKey);
      if (savedMode == AppThemeMode.light.name) {
        _themeMode = AppThemeMode.light;
      } else if (savedMode == AppThemeMode.dark.name) {
        _themeMode = AppThemeMode.dark;
      }
      final customRaw = sp.getString(_customThemesKey);
      if (customRaw != null && customRaw.isNotEmpty) {
        final decoded = jsonDecode(customRaw);
        if (decoded is Map) {
          for (final mode in AppThemeMode.values) {
            final entry = decoded[mode.name];
            if (entry is Map) {
              _customThemes[mode] = CustomThemePalette.fromJson(
                Map<String, dynamic>.from(entry),
              );
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_themeModeKey, mode.name);
    } catch (_) {}
  }

  Future<void> saveCustomTheme(
    AppThemeMode mode,
    CustomThemePalette palette,
  ) async {
    _customThemes[mode] = palette;
    notifyListeners();
    try {
      final sp = await SharedPreferences.getInstance();
      final payload = {
        for (final entry in _customThemes.entries)
          entry.key.name: entry.value.toJson(),
      };
      await sp.setString(_customThemesKey, jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> resetCustomTheme(AppThemeMode mode) async {
    _customThemes.remove(mode);
    notifyListeners();
    try {
      final sp = await SharedPreferences.getInstance();
      if (_customThemes.isEmpty) {
        await sp.remove(_customThemesKey);
      } else {
        final payload = {
          for (final entry in _customThemes.entries)
            entry.key.name: entry.value.toJson(),
        };
        await sp.setString(_customThemesKey, jsonEncode(payload));
      }
    } catch (_) {}
  }

  Future<void> _loadTimetablePrefs(String userId) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final savedBatch = sp.getString('$_timetableBatchKeyPrefix$userId');
      if (savedBatch != null && savedBatch.trim().isNotEmpty) {
        _preferredBatch = savedBatch.trim().toUpperCase();
      }
      _classReminderEnabled =
          sp.getBool('$_timetableAlertKeyPrefix$userId') ?? false;
      _cachedAttendanceSnapshot = await attendanceCache.readAttendanceSnapshot(
        userId,
      );
    } catch (_) {}
  }

  Future<void> setPreferredBatch(String batch) async {
    final clean = batch.trim().isEmpty ? 'ALL' : batch.trim().toUpperCase();
    _preferredBatch = clean;
    notifyListeners();
    final uid = _session?.user.id ?? _profile.id;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString('$_timetableBatchKeyPrefix$uid', clean);
    } catch (_) {}
    await _rescheduleAlerts();
    unawaited(syncHomeWidgetSnapshot());
  }

  Future<void> setClassReminderEnabled(bool enabled) async {
    _classReminderEnabled = enabled;
    notifyListeners();
    final uid = _session?.user.id ?? _profile.id;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('$_timetableAlertKeyPrefix$uid', enabled);
    } catch (_) {}
    await _rescheduleAlerts();
    showToast(
      enabled
          ? 'Pre-class alerts enabled (10m before classes)'
          : 'Pre-class alerts turned off',
    );
  }

  Future<void> refreshCachedAttendanceSnapshot() async {
    final uid = _session?.user.id ?? _profile.id;
    try {
      _cachedAttendanceSnapshot = await attendanceCache.readAttendanceSnapshot(
        uid,
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _hydrateCachedState(String userId) async {
    await _loadTimetablePrefs(userId);
    final cached = await _cache.readCachedAppState(userId);
    if (cached == null) return;
    _profile = cached.profile;
    _role = cached.role;
    _courseAlerts = cached.courseAlerts;
    _reminderPrefs = await notifications.mergeWithDeviceSoundPrefs(
      cached.reminderPrefs,
    );
    final pending = await _cache.readPendingCompletions(userId);
    _pendingCompletionCount = pending.length;
    _deadlines = _cache.applyPendingCompletions(cached.deadlines, pending);
    _assets = cached.assets;
    _subjects = cached.subjects;
    _rooms = cached.rooms;
    _participants = cached.participants;
    _roomMembers = cached.roomMembers;
    _dmConversations = cached.dmConversations;
    _timetableMetaByRoom
      ..clear()
      ..addAll(cached.timetableMetaByRoom);
    _timetableSlotsByRoom
      ..clear()
      ..addAll(cached.timetableSlotsByRoom);
    if (_timetableMetaByRoom.isEmpty && cached.timetableMeta != null) {
      final rid = cached.timetableMeta!.roomId.isNotEmpty
          ? cached.timetableMeta!.roomId
          : (_activeStudentRoomId ?? '');
      if (rid.isNotEmpty) {
        _timetableMetaByRoom[rid] = cached.timetableMeta!;
        _timetableSlotsByRoom[rid] = cached.timetableSlots;
      }
    }
    notifyListeners();
    unawaited(syncHomeWidgetSnapshot());
  }

  Future<void> _handleAuthChange(AuthChangeEvent event, Session? next) async {
    _session = next;
    if (next != null) {
      _isAuthenticated = true;
      await _cache.writeLastActiveUserId(next.user.id);
      await _hydrateCachedState(next.user.id);
      _setupRealtime();
      _startPeriodicTimers();
      unawaited(refreshRemoteData());
    } else if (event == AuthChangeEvent.signedOut) {
      _isAuthenticated = false;
      _teardownRealtime();
      _stopPeriodicTimers();
    }
    notifyListeners();
  }

  Future<String?> signInWithEmail(
    String email,
    String password, {
    bool notify = true,
    bool triggerRefresh = true,
  }) async {
    if (!isSupabaseConfigured) {
      return 'Cloud authentication service is unavailable.';
    }
    final cleaned = email.trim().toLowerCase();
    final targetEmail = cleaned == 'maxpain'
        ? 'maxpain@academicshub.com'
        : cleaned;
    try {
      final res = await retryOnNetworkGlitch(
        () => SupabaseClientService.client.auth.signInWithPassword(
          email: targetEmail,
          password: password,
        ),
      );
      final ses = res.session;
      if (ses == null) return 'Unable to start session. Please try again.';
      _session = ses;
      _isAuthenticated = true;
      await _cache.writeLastActiveUserId(ses.user.id);
      await _cache.writeAuthVaultRecord(
        AuthVaultRecord(
          userId: ses.user.id,
          email: targetEmail,
          password: password,
          accessToken: ses.accessToken,
          refreshToken: ses.refreshToken,
          expiresAt: ses.expiresAt,
          savedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      if (notify) notifyListeners();
      if (triggerRefresh) unawaited(refreshRemoteData());
      return null;
    } catch (err) {
      if (isNetworkError(err)) {
        unawaited(connectivity.checkNow());
      }
      return extractErrorInfo(
        err,
        fallbackMessage: 'Unable to sign in. Please try again.',
      ).message;
    }
  }

  Future<void> _applyInitialAvatarAfterSignup({
    required String userId,
    required String email,
    required AvatarConfig initialAvatar,
  }) async {
    _profile = _profile.copyWith(id: userId, avatarConfig: initialAvatar);
    _roomMembers = _roomMembers
        .map(
          (m) => m.id == userId ? m.copyWith(avatarConfig: initialAvatar) : m,
        )
        .toList();
    try {
      await _academic
          .updateProfileField(userId, {'avatar_config': initialAvatar.toJson()})
          .timeout(const Duration(seconds: 6));
      final existing = await _cache.readPendingAvatar();
      if (existing != null && existing.matches(userId: userId, email: email)) {
        await _cache.clearPendingAvatar();
      }
    } catch (_) {
      await _cache.writePendingAvatar(
        config: initialAvatar,
        userId: userId,
        email: email,
      );
      showToast('Account created. Avatar will sync shortly.');
    }
    await _writeSnapshotToCache(userId);
  }

  Future<({String? error, bool needsEmailConfirm})> signUpWithEmail({
    required String email,
    required String password,
    required String fullName,
    required String rollNumber,
    required String roomCode,
    AvatarConfig? initialAvatar,
  }) async {
    try {
      await _academic.registerWithRoomCode(
        roomCode: roomCode,
        email: email,
        password: password,
        fullName: fullName,
        rollNumber: rollNumber,
      );
      final signInErr = await signInWithEmail(
        email,
        password,
        notify: initialAvatar == null,
        triggerRefresh: initialAvatar == null,
      );
      if (signInErr != null) {
        return (error: signInErr, needsEmailConfirm: false);
      }
      if (initialAvatar != null && _session != null) {
        await _applyInitialAvatarAfterSignup(
          userId: _session!.user.id,
          email: email,
          initialAvatar: initialAvatar,
        );
        notifyListeners();
        unawaited(refreshRemoteData());
      }
      return (error: null, needsEmailConfirm: false);
    } catch (err) {
      if (isSchemaMissingError(err)) {
        try {
          final res = await SupabaseClientService.client.auth.signUp(
            email: email.trim().toLowerCase(),
            password: password,
            data: {
              'full_name': fullName.trim().toUpperCase(),
              'roll_number': rollNumber.trim().toUpperCase(),
              'room_code': roomCode.trim().toUpperCase(),
            },
          );
          if (res.session == null) {
            if (initialAvatar != null) {
              await _cache.writePendingAvatar(
                config: initialAvatar,
                email: email,
              );
            }
            return (error: null, needsEmailConfirm: true);
          }
          _session = res.session;
          _isAuthenticated = true;
          if (initialAvatar != null) {
            await _applyInitialAvatarAfterSignup(
              userId: res.session!.user.id,
              email: email,
              initialAvatar: initialAvatar,
            );
          }
          notifyListeners();
          unawaited(refreshRemoteData());
          return (error: null, needsEmailConfirm: false);
        } catch (fallbackErr) {
          return (
            error: extractErrorInfo(fallbackErr).message,
            needsEmailConfirm: false,
          );
        }
      }
      if (isNetworkError(err)) {
        unawaited(connectivity.checkNow());
      }
      return (
        error: extractErrorInfo(
          err,
          fallbackMessage: 'Unable to create account. Please try again.',
        ).message,
        needsEmailConfirm: false,
      );
    }
  }

  Future<String?> resetPasswordForEmail(String email) async {
    try {
      await retryOnNetworkGlitch(
        () => SupabaseClientService.client.auth.resetPasswordForEmail(
          email.trim().toLowerCase(),
        ),
      );
      return null;
    } catch (err) {
      if (isNetworkError(err)) {
        unawaited(connectivity.checkNow());
      }
      return extractErrorInfo(
        err,
        fallbackMessage: 'Could not send password reset email.',
      ).message;
    }
  }

  Future<void> signOut() async {
    final uid = _session?.user.id ?? _profile.id;
    _teardownRealtime();
    _stopPeriodicTimers();
    try {
      await SupabaseClientService.client.auth.signOut();
    } catch (_) {}
    await _cache.clearAuthVaultRecord();
    await _cache.clearLastActiveUserId();
    await _cache.clearCachedAppState(uid);
    _session = null;
    _isAuthenticated = false;
    _profile = UserProfileRecord.defaults;
    _role = UserRole.student;
    _deadlines = const [];
    _assets = const [];
    _rooms = const [];
    _subjects = const [];
    _participants = const [];
    _roomMembers = const [];
    _dmConversations = const [];
    _dmSchemaReady = true;
    _activeDmConversationId = null;
    _activeRoomChat = false;
    _lastRegisteredPushSignature = null;
    _pushTokenRegistered = false;
    _hasCompletedRemoteSyncOnce = false;
    _seenDeadlineIds = <String>{};
    _seenDmAtByConv = <String, int>{};
    _adminPopups = const [];
    _activeAdminPopup = null;
    _activePatchUpdate = null;
    _pendingApkUpdate = null;
    notifyListeners();
    unawaited(syncHomeWidgetSnapshot());
  }

  Future<ClassRoom?> verifyRoomCode(String code) async {
    return _academic.verifySecretRoomCode(code);
  }

  Future<void> refreshRemoteData() async {
    final ses = _session;
    if (ses == null || _syncInFlight) return;
    _syncInFlight = true;
    _syncStatus = SyncStatus.syncing;
    notifyListeners();

    try {
      final uid = ses.user.id;
      await _flushPendingCompletions(uid);

      final fetchedProfile = await _academic.fetchUserProfile(uid);
      if (fetchedProfile != null) {
        _profile = fetchedProfile;
        _role = fetchedProfile.role;
        _courseAlerts = Map<String, bool>.from(fetchedProfile.courseAlerts);
        _reminderPrefs = await notifications.mergeWithDeviceSoundPrefs(
          fetchedProfile.reminderPrefs,
        );
      }

      // Flush any avatar saved during signup/email-confirmation before rendering.
      final pendingAvatarRes = await _cache.flushPendingAvatar(
        userId: uid,
        email: ses.user.email ?? _profile.email,
        saveRemote: (cfg) =>
            _academic.updateProfileField(uid, {'avatar_config': cfg.toJson()}),
      );
      if (pendingAvatarRes.avatar != null) {
        _profile = _profile.copyWith(avatarConfig: pendingAvatarRes.avatar!);
      }

      final cachedIds = await offlineAssets.getCachedAssetIds();
      final pending = await _cache.readPendingCompletions(uid);
      _pendingCompletionCount = pending.length;

      final results = await Future.wait([
        _academic.fetchDeadlinesForUser(
          uid,
          roomId: _profile.roomId,
          role: _role,
        ),
        _academic.fetchAssets(
          roomId: _profile.roomId,
          role: _role,
          cachedAssetIds: cachedIds,
        ),
        _academic.fetchSubjects(
          _role == UserRole.admin ? null : _profile.roomId,
        ),
        _academic.fetchRooms(),
        _academic.fetchRoomMembers(
          _role == UserRole.admin ? null : _profile.roomId,
        ),
        _academic.fetchRoomPresence(
          _role == UserRole.admin ? null : _profile.roomId,
        ),
        _academic.fetchAppUpdates(),
        _academic.fetchAdminPopups(),
        _academic.fetchDmConversations(),
        _academic.fetchRoomTimetable(
          _profile.roomId ?? (_rooms.isNotEmpty ? _rooms.first.id : null),
        ),
      ]);

      final rawDeadlines = results[0] as List<DeadlineItem>;
      _deadlines = _cache.applyPendingCompletions(rawDeadlines, pending);
      _assets = results[1] as List<AssetItem>;
      _subjects = results[2] as List<CourseInfo>;
      _rooms = results[3] as List<ClassRoom>;

      final membersRes =
          results[4] as ({List<RoomMember> members, bool unavailable});
      _roomMembers = membersRes.members;
      _roomMembersUnavailable = membersRes.unavailable;

      _memberLastSeenMap = results[5] as Map<String, String>;
      _recomputeOnlineMembers();

      _appUpdates = results[6] as List<AppPatchUpdate>;
      _adminPopups = results[7] as List<AdminPopupMessage>;

      final dmRes =
          results[8]
              as ({List<DmConversation> conversations, bool schemaReady});
      _dmConversations = dmRes.conversations;
      _dmSchemaReady = dmRes.schemaReady;

      final ttRes =
          results[9]
              as ({
                RoomTimetableMeta? meta,
                List<TimetableSlot> slots,
                bool schemaReady,
              });
      final primaryRid =
          _profile.roomId ?? (_rooms.isNotEmpty ? _rooms.first.id : null);
      if (primaryRid != null && primaryRid.isNotEmpty) {
        if (ttRes.meta != null) {
          _timetableMetaByRoom[primaryRid] = ttRes.meta!;
        } else {
          _timetableMetaByRoom.remove(primaryRid);
        }
        _timetableSlotsByRoom[primaryRid] = ttRes.slots;
      }
      _timetableSchemaReady = ttRes.schemaReady;

      await _loadTimetablePrefs(uid);

      if (_role == UserRole.admin) {
        _participants = await _academic.fetchRoomParticipants();
      } else {
        _participants = const [];
      }

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (_hasCompletedRemoteSyncOnce && !kIsWeb) {
        var newDeadlineCount = 0;
        for (final d in _deadlines) {
          if (_seenDeadlineIds.contains(d.id)) continue;
          if (d.completed || d.dueAt <= nowMs) continue;
          if (_courseAlerts[d.courseCode] == false) continue;
          if (newDeadlineCount >= 2) break;
          newDeadlineCount += 1;
          unawaited(
            notifications.sendImmediatePhoneAlert(
              title: 'New ${d.type.wireValue}: ${d.courseCode}',
              body: '"${d.title}" — ${d.submissionMode}.',
              prefs: _reminderPrefs,
              dedupKey: '${d.id}:${d.dueAt}:${d.title}',
              routePayload: '/',
            ),
          );
        }
        _notifyNewUnreadDms(uid);
      } else {
        for (final c in _dmConversations) {
          if (c.lastMessageAtMs > 0) {
            _seenDmAtByConv[c.id] = c.lastMessageAtMs;
          }
        }
      }
      _seenDeadlineIds = _deadlines.map((d) => d.id).toSet();
      _hasCompletedRemoteSyncOnce = true;

      await _evaluatePopupsAndUpdates(uid);
      await _rescheduleAlerts();
      unawaited(syncHomeWidgetSnapshot());
      unawaited(_registerPushTokenIfPossible(uid));
      unawaited(_academic.touchMemberPresence(_profile.roomId));

      await _writeSnapshotToCache(uid);

      _syncStatus = SyncStatus.synced;
      _syncMessage = null;
    } catch (err) {
      _syncStatus = SyncStatus.error;
      _syncMessage = extractErrorInfo(err).message;
    } finally {
      _syncInFlight = false;
      notifyListeners();
    }
  }

  Future<void> _writeSnapshotToCache(String uid) async {
    await _cache.writeCachedAppState(
      uid,
      CachedAppSnapshot(
        userId: uid,
        profile: _profile,
        role: _role,
        courseAlerts: _courseAlerts,
        reminderPrefs: _reminderPrefs,
        deadlines: _deadlines,
        assets: _assets,
        subjects: _subjects,
        rooms: _rooms,
        participants: _participants,
        roomMembers: _roomMembers,
        dmConversations: _dmConversations,
        timetableMeta: timetableMeta,
        timetableSlots: timetableSlots,
        timetableMetaByRoom: Map<String, RoomTimetableMeta>.from(
          _timetableMetaByRoom,
        ),
        timetableSlotsByRoom: Map<String, List<TimetableSlot>>.from(
          _timetableSlotsByRoom,
        ),
        latestPatchUpdate: _appUpdates.isNotEmpty ? _appUpdates.first : null,
        savedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> _flushPendingCompletions(String userId) async {
    final pending = await _cache.readPendingCompletions(userId);
    if (pending.isEmpty) return;
    final flushed = <String>[];
    for (final p in pending) {
      try {
        await _academic.toggleDeadlineCompletion(
          deadlineId: p.deadlineId,
          userId: userId,
          completed: p.completed,
        );
        flushed.add(p.deadlineId);
      } catch (_) {}
    }
    if (flushed.isNotEmpty) {
      await _cache.removePendingCompletions(userId, flushed);
    }
  }

  Future<void> _evaluatePopupsAndUpdates(String userId) async {
    final dismissedPopups = await _cache.getDismissedPopupIds(userId);
    for (final popup in _adminPopups) {
      if (dismissedPopups.contains(popup.id)) continue;
      final roomOk =
          popup.targetRoomId == null || popup.targetRoomId == _profile.roomId;
      final userOk = popup.targetUserId == null || popup.targetUserId == userId;
      if (roomOk && userOk) {
        _activeAdminPopup = popup;
        break;
      }
    }

    if (_appUpdates.isNotEmpty) {
      final latest = _appUpdates.first;
      final isNewer = isRemoteUpdateNewer(
        latest.versionLabel,
        installedVersion: _installedAppVersion,
        installedBuildCode: _installedBuildCode,
      );
      if (isNewer && !kIsWeb) {
        _pendingApkUpdate = latest;
        final dismissedUpdate = await _cache.getDismissedUpdateId();
        if (dismissedUpdate != latest.id) {
          _activePatchUpdate = latest;
        }
      } else {
        _pendingApkUpdate = null;
      }
    }
  }

  Future<void> _rescheduleAlerts() async {
    _scheduledAlertCount = await notifications.syncUpcomingDeadlineAlerts(
      deadlines: _deadlines,
      courseAlerts: _courseAlerts,
      prefs: _reminderPrefs,
      userRoomId: _profile.roomId,
      role: _role,
      timetableMeta: timetableMeta,
      timetableSlots: timetableSlots,
      selectedBatch: _preferredBatch,
      classReminderEnabled: _classReminderEnabled,
    );
  }

  Future<void> _registerPushTokenIfPossible(
    String userId, {
    String? tokenOverride,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final token = (tokenOverride ?? await notifications.getFcmDeviceToken())
        ?.trim();
    if (token == null || token.isEmpty) return;
    final channelId = await notifications.resolveChannelId(_reminderPrefs);
    final signature = '$userId|${_profile.roomId ?? ''}|$token|$channelId';
    if (signature == _lastRegisteredPushSignature) return;
    try {
      await _academic.upsertDevicePushToken(
        userId: userId,
        roomId: _profile.roomId,
        devicePushToken: token,
        platform: 'android',
        appVersion: '$_installedAppVersion|$channelId',
      );
      _lastRegisteredPushSignature = signature;
      _pushTokenRegistered = true;
    } catch (_) {}
  }

  void _recomputeOnlineMembers() {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final online = <String>{};
    for (final entry in _memberLastSeenMap.entries) {
      final ts = DateTime.tryParse(entry.value)?.millisecondsSinceEpoch ?? 0;
      if (nowMs - ts <= 120000) {
        online.add(entry.key);
      }
    }
    if (_session?.user.id != null) {
      online.add(_session!.user.id);
    }
    _onlineMemberIds = online;
  }

  void setActiveDmConversation(String? conversationId) {
    _activeDmConversationId = conversationId;
  }

  void setActiveRoomChat(bool active) {
    _activeRoomChat = active;
  }

  String? consumePendingNotificationRoute() =>
      notifications.consumePendingLaunchRoute();

  void _notifyNewUnreadDms(String uid) {
    if (kIsWeb) return;
    for (final conv in _dmConversations) {
      final prevMs = _seenDmAtByConv[conv.id] ?? 0;
      if (conv.lastMessageAtMs <= prevMs) continue;
      _seenDmAtByConv[conv.id] = conv.lastMessageAtMs;
      if (!conv.hasUnreadFor(uid)) continue;
      if (_activeDmConversationId == conv.id) continue;

      final peerId = conv.peerIdFor(uid);
      var peerName = 'Class Member';
      for (final m in _roomMembers) {
        if (m.id == peerId) {
          peerName = m.fullName;
          break;
        }
      }
      unawaited(
        notifications.sendImmediatePhoneAlert(
          title: peerName,
          body: conv.lastMessageText,
          prefs: _reminderPrefs,
          dedupKey: 'dm:${conv.id}:${conv.lastMessageAt}',
          bypassQuietHours: true,
          channelIdOverride: 'dm-messages',
          routePayload: '/dm/$peerId',
        ),
      );
    }
  }

  Future<void> refreshDmConversations() async {
    if (_session == null) return;
    try {
      final res = await _academic.fetchDmConversations();
      _dmConversations = res.conversations;
      _dmSchemaReady = res.schemaReady;
      notifyListeners();
      final uid = _session?.user.id;
      if (uid != null &&
          _activeDmConversationId != null &&
          _dmConversations.any(
            (c) => c.id == _activeDmConversationId && c.hasUnreadFor(uid),
          )) {
        unawaited(markDmRead(_activeDmConversationId!));
      } else if (uid != null && _hasCompletedRemoteSyncOnce) {
        _notifyNewUnreadDms(uid);
      }
    } catch (_) {}
  }

  Future<DmConversation> openOrStartDm(String peerId) async {
    final conv = await _academic.getOrCreateDmConversation(peerId);
    _dmConversations = [
      conv,
      ..._dmConversations.where((c) => c.id != conv.id),
    ];
    _dmSchemaReady = true;
    notifyListeners();
    return conv;
  }

  Future<void> markDmRead(String conversationId) async {
    final uid = _session?.user.id;
    if (uid == null) return;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    _dmConversations = _dmConversations.map((c) {
      if (c.id != conversationId) return c;
      return c.userLow == uid
          ? c.copyWith(userLowLastReadAt: nowIso)
          : c.copyWith(userHighLastReadAt: nowIso);
    }).toList();
    notifyListeners();
    try {
      final serverTs = await _academic.markDmConversationRead(conversationId);
      if (serverTs != null && serverTs.isNotEmpty) {
        _dmConversations = _dmConversations.map((c) {
          if (c.id != conversationId) return c;
          return c.userLow == uid
              ? c.copyWith(userLowLastReadAt: serverTs)
              : c.copyWith(userHighLastReadAt: serverTs);
        }).toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> refreshRoomMembers() async {
    final res = await _academic.fetchRoomMembers(
      _role == UserRole.admin ? null : _profile.roomId,
    );
    _roomMembers = res.members;
    _roomMembersUnavailable = res.unavailable;
    _memberLastSeenMap = await _academic.fetchRoomPresence(
      _role == UserRole.admin ? null : _profile.roomId,
    );
    _recomputeOnlineMembers();
    notifyListeners();
  }

  Future<void> refreshTimetable({String? roomId}) async {
    final targetRoomId = roomId ?? _activeStudentRoomId;
    if (targetRoomId == null || targetRoomId.isEmpty) return;
    try {
      final res = await _academic.fetchRoomTimetable(targetRoomId);
      if (res.meta != null) {
        _timetableMetaByRoom[targetRoomId] = res.meta!;
      } else {
        _timetableMetaByRoom.remove(targetRoomId);
      }
      _timetableSlotsByRoom[targetRoomId] = res.slots;
      _timetableSchemaReady = res.schemaReady;
      notifyListeners();
      final uid = _session?.user.id;
      if (uid != null) {
        await _writeSnapshotToCache(uid);
      }
      if (targetRoomId == _activeStudentRoomId) {
        await _rescheduleAlerts();
        unawaited(syncHomeWidgetSnapshot());
      }
    } catch (_) {}
  }

  Future<String?> saveTimetableMeta(RoomTimetableMeta meta) async {
    final rid = meta.roomId;
    if (rid.isEmpty) return 'Room ID is missing.';
    try {
      final uid = _session?.user.id;
      if (_session == null) {
        _timetableMetaByRoom[rid] = meta;
        notifyListeners();
        return null;
      }
      final saved = await _academic.upsertRoomTimetableMeta(
        meta,
        updatedBy: uid,
      );
      _timetableMetaByRoom[rid] = saved;
      _timetableSchemaReady = true;
      if (_role == UserRole.admin) {
        final roomIdx = _rooms.indexWhere((r) => r.id == rid);
        if (roomIdx != -1) {
          final existingRoom = _rooms[roomIdx];
          final nextTeacher = saved.classTeacher.trim();
          if (existingRoom.classTeacher.trim() != nextTeacher) {
            try {
              final updatedRoom = await _academic.updateRoomDetails(
                roomId: rid,
                secretCode: existingRoom.secretCode,
                classTeacher: nextTeacher,
              );
              _rooms = _rooms
                  .map((r) => r.id == rid ? updatedRoom : r)
                  .toList();
            } catch (_) {}
          }
        }
      }
      notifyListeners();
      if (uid != null) await _writeSnapshotToCache(uid);
      if (rid == _activeStudentRoomId) {
        await _rescheduleAlerts();
        unawaited(syncHomeWidgetSnapshot());
      }
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> saveTimetableSlot(
    TimetableSlot slot, {
    RoomTimetableMeta? ensureMeta,
    bool forceSaveMeta = false,
  }) async {
    final rid = slot.roomId;
    if (rid.isEmpty) return 'Room ID is missing.';
    try {
      final uid = _session?.user.id;
      final existingSlots =
          _timetableSlotsByRoom[rid] ?? const <TimetableSlot>[];
      if (_session == null) {
        final nextId = slot.id.isEmpty
            ? 'local-${DateTime.now().millisecondsSinceEpoch}'
            : slot.id;
        final saved = slot.copyWith(id: nextId);
        if (ensureMeta != null &&
            (forceSaveMeta || _timetableMetaByRoom[rid] == null)) {
          _timetableMetaByRoom[rid] = ensureMeta;
        }
        _timetableSlotsByRoom[rid] = [
          ...existingSlots.where((s) => s.id != nextId),
          saved,
        ];
        notifyListeners();
        return null;
      }

      if (ensureMeta != null &&
          (forceSaveMeta || _timetableMetaByRoom[rid] == null)) {
        _timetableMetaByRoom[rid] = await _academic.upsertRoomTimetableMeta(
          ensureMeta,
          updatedBy: uid,
        );
      } else if (_timetableMetaByRoom[rid] == null) {
        _timetableMetaByRoom[rid] = await _academic.upsertRoomTimetableMeta(
          effectiveTimetableMetaForRoom(rid),
          updatedBy: uid,
        );
      }

      final saved = await _academic.upsertTimetableSlot(slot);
      _timetableSlotsByRoom[rid] = [
        ...existingSlots.where((s) => s.id != saved.id && s.id != slot.id),
        saved,
      ];
      _timetableSchemaReady = true;
      notifyListeners();
      if (uid != null) await _writeSnapshotToCache(uid);
      if (rid == _activeStudentRoomId) {
        await _rescheduleAlerts();
        unawaited(syncHomeWidgetSnapshot());
      }
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> deleteTimetableSlot(String slotId, {String? roomId}) async {
    try {
      if (_session != null && !slotId.startsWith('local-')) {
        await _academic.deleteTimetableSlot(slotId);
      }
      if (roomId != null && roomId.isNotEmpty) {
        _timetableSlotsByRoom[roomId] =
            (_timetableSlotsByRoom[roomId] ?? const [])
                .where((s) => s.id != slotId)
                .toList();
      } else {
        for (final rid in _timetableSlotsByRoom.keys.toList()) {
          _timetableSlotsByRoom[rid] = _timetableSlotsByRoom[rid]!
              .where((s) => s.id != slotId)
              .toList();
        }
      }
      notifyListeners();
      final uid = _session?.user.id;
      if (uid != null) await _writeSnapshotToCache(uid);
      await _rescheduleAlerts();
      unawaited(syncHomeWidgetSnapshot());
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> syncSubjectsFromTimetable(String roomId) async {
    try {
      final count = await _academic.syncRoomSubjectsFromTimetable(
        roomId: roomId,
        slots: timetableSlotsForRoom(roomId),
      );
      if (count == 0) return 'No course codes found in timetable.';
      await refreshRemoteData();
      showToast('Synced $count courses into Room Subjects');
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  void _setupRealtime() {
    _teardownRealtime();
    final client = SupabaseClientService.client;
    _realtimeChannel = client
        .channel('samay-live-sync')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'deadlines',
          callback: (_) => unawaited(refreshRemoteData()),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'assets',
          callback: (_) => unawaited(refreshRemoteData()),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'room_subjects',
          callback: (_) => unawaited(refreshRemoteData()),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'app_popups',
          callback: (_) => unawaited(refreshRemoteData()),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'app_updates',
          callback: (_) => unawaited(refreshRemoteData()),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'member_presence',
          callback: (_) => unawaited(refreshRoomMembers()),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'dm_conversations',
          callback: (_) => unawaited(refreshDmConversations()),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'room_timetables',
          callback: (payload) {
            final rid =
                payload.newRecord['room_id']?.toString() ??
                payload.oldRecord['room_id']?.toString();
            if (rid != null && rid.isNotEmpty) {
              if (_timetableMetaByRoom.containsKey(rid) ||
                  rid == _activeStudentRoomId) {
                unawaited(refreshTimetable(roomId: rid));
              }
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'room_timetable_slots',
          callback: (payload) {
            final rid =
                payload.newRecord['room_id']?.toString() ??
                payload.oldRecord['room_id']?.toString();
            if (rid != null && rid.isNotEmpty) {
              if (_timetableSlotsByRoom.containsKey(rid) ||
                  rid == _activeStudentRoomId) {
                unawaited(refreshTimetable(roomId: rid));
              }
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'room_messages',
          callback: (payload) {
            if (_activeRoomChat || kIsWeb) return;
            final record = payload.newRecord;
            if (record.isEmpty) return;
            final uid = _session?.user.id;
            final senderId = record['sender_id']?.toString() ?? '';
            final msgRoomId = record['room_id']?.toString() ?? '';
            if (uid == null || senderId == uid) return;
            if (_role != UserRole.admin &&
                _profile.roomId != null &&
                msgRoomId != _profile.roomId) {
              return;
            }
            final senderName =
                record['sender_name']?.toString().trim() ?? 'Class Member';
            final body = record['body']?.toString().trim() ?? '';
            if (body.isEmpty) return;
            final msgId = record['id']?.toString() ?? '';
            unawaited(
              notifications.sendImmediatePhoneAlert(
                title: '$senderName • Room Chat',
                body: body,
                prefs: _reminderPrefs,
                dedupKey: 'room-msg:$msgId',
                bypassQuietHours: false,
                channelIdOverride: 'room-messages',
                routePayload: '/room-chat',
              ),
            );
          },
        )
        .subscribe();
  }

  void _teardownRealtime() {
    if (_realtimeChannel != null) {
      SupabaseClientService.client.removeChannel(_realtimeChannel!);
      _realtimeChannel = null;
    }
  }

  void _startPeriodicTimers() {
    _stopPeriodicTimers();
    _presenceTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (isSignedIn) {
        unawaited(_academic.touchMemberPresence(_profile.roomId));
      }
    });
    _expiryPruneTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final filtered = _deadlines.where((d) => d.dueAt > nowMs).toList();
      if (filtered.length != _deadlines.length) {
        _deadlines = filtered;
        notifyListeners();
      }
    });
  }

  void _stopPeriodicTimers() {
    _presenceTimer?.cancel();
    _presenceTimer = null;
    _expiryPruneTimer?.cancel();
    _expiryPruneTimer = null;
  }

  // Search & UI Overlay actions
  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  void toggleSearch() {
    _isSearchOpen = !_isSearchOpen;
    if (!_isSearchOpen) _searchQuery = '';
    notifyListeners();
  }

  void closeSearch() {
    _isSearchOpen = false;
    _searchQuery = '';
    notifyListeners();
  }

  void setCreateTab(String tab) {
    _createTab = tab;
    notifyListeners();
  }

  void openCreateSheet([String initialTab = 'deadline']) {
    _createTab = initialTab;
    _isCreateSheetOpen = true;
    notifyListeners();
  }

  void closeCreateSheet() {
    _isCreateSheetOpen = false;
    notifyListeners();
  }

  void openPreviewAsset(AssetItem asset) {
    _previewAssetId = asset.id;
    notifyListeners();
  }

  void closePreviewAsset() {
    _previewAssetId = null;
    notifyListeners();
  }

  void markAssetOfflineCached(String id) {
    _assets = _assets
        .map((a) => a.id == id ? a.copyWith(offlineCached: true) : a)
        .toList();
    notifyListeners();
  }

  // Toast & Popup feedback
  void showToast(String message, {bool isSuccess = true}) {
    _toastTimer?.cancel();
    _activeToast = AppToastItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      isSuccess: isSuccess,
      message: message,
    );
    notifyListeners();
    _toastTimer = Timer(const Duration(seconds: 3), dismissToast);
  }

  void dismissToast() {
    _toastTimer?.cancel();
    if (_activeToast == null) return;
    _activeToast = null;
    notifyListeners();
  }

  void showErrorPopup(String title, [String? message, String? code]) {
    _enqueuePopup(false, title, message, code);
  }

  void showSuccessPopup(String title, [String? message]) {
    _enqueuePopup(true, title, message);
  }

  void _enqueuePopup(
    bool isSuccess,
    String title,
    String? message, [
    String? code,
  ]) {
    final cleanTitle = message != null && message.trim().isNotEmpty
        ? title.trim()
        : (isSuccess ? 'Updated' : 'Error');
    final cleanMsg = message != null && message.trim().isNotEmpty
        ? message.trim()
        : title.trim();
    _popupQueue.add(
      AppPopupItem(
        id: '${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(999)}',
        isSuccess: isSuccess,
        title: cleanTitle,
        message: cleanMsg,
        code: code,
      ),
    );
    notifyListeners();
  }

  void dismissPopup([bool clearAll = false]) {
    if (_popupQueue.isEmpty) return;
    if (clearAll) {
      _popupQueue.clear();
    } else {
      _popupQueue.removeAt(0);
    }
    notifyListeners();
  }

  // Deadlines & Assets CRUD
  Future<void> toggleDeadlineComplete(String id) async {
    final idx = _deadlines.indexWhere((d) => d.id == id);
    if (idx == -1) return;
    final nextVal = !_deadlines[idx].completed;
    _deadlines = [
      for (var i = 0; i < _deadlines.length; i += 1)
        if (i == idx)
          _deadlines[i].copyWith(completed: nextVal)
        else
          _deadlines[i],
    ];
    notifyListeners();
    unawaited(syncHomeWidgetSnapshot());

    final uid = _session?.user.id ?? _profile.id;
    try {
      await _academic.toggleDeadlineCompletion(
        deadlineId: id,
        userId: uid,
        completed: nextVal,
      );
      await _rescheduleAlerts();
    } catch (_) {
      await _cache.upsertPendingCompletion(uid, id, nextVal);
      _pendingCompletionCount = (await _cache.readPendingCompletions(uid))
          .length;
      notifyListeners();
    }
  }

  Future<String?> addDeadline(NewDeadlineInput input) async {
    final uid = _session?.user.id;
    if (uid == null) return 'Sign in required.';
    try {
      final code = resolveCourseCodeFallback(input.subject, classSubjects);
      final targetRoomId = _role == UserRole.admin
          ? input.roomId
          : _profile.roomId;
      await _academic.createDeadline(
        input: NewDeadlineInput(
          title: input.title,
          subject: input.subject,
          type: input.type,
          dueAt: input.dueAt,
          hoursFromNow: input.hoursFromNow,
          description: input.description,
          submissionMode: input.submissionMode,
          roomId: targetRoomId,
        ),
        createdBy: uid,
        postedBy: _role == UserRole.admin
            ? UploaderRole.faculty
            : UploaderRole.cr,
        courseCode: code,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> updateDeadline(String id, NewDeadlineInput input) async {
    try {
      final code = resolveCourseCodeFallback(input.subject, classSubjects);
      await _academic.updateDeadline(id, input: input, courseCode: code);
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> deleteDeadline(String id) async {
    try {
      await _academic.deleteDeadline(id);
      _deadlines = _deadlines.where((d) => d.id != id).toList();
      notifyListeners();
      unawaited(syncHomeWidgetSnapshot());
      await _rescheduleAlerts();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> addAsset(NewAssetInput input) async {
    final uid = _session?.user.id;
    if (uid == null) return 'Sign in required.';
    try {
      final code = resolveCourseCodeFallback(input.subject, classSubjects);
      String? storagePath;
      String? fileUrl;
      if (input.pickedFile != null && input.pickedFile!.bytes != null) {
        final uploaded = await _academic.uploadStorageBytes(
          courseCode: code,
          fileName: input.pickedFile!.name,
          bytes: Uint8List.fromList(input.pickedFile!.bytes!),
          contentType:
              input.pickedFile!.mimeType ??
              inferMimeTypeFromAsset(input.fileType, input.pickedFile!.name),
        );
        storagePath = uploaded.storagePath;
        fileUrl = uploaded.fileUrl;
      }
      final targetRoomId = _role == UserRole.admin
          ? input.roomId
          : _profile.roomId;
      await _academic.createAsset(
        input: NewAssetInput(
          title: input.title,
          subject: input.subject,
          category: input.category,
          fileType: input.fileType,
          sizeLabel: input.sizeLabel,
          summary: input.summary,
          pickedFile: input.pickedFile,
          roomId: targetRoomId,
        ),
        createdBy: uid,
        uploaderRole: _role == UserRole.admin
            ? UploaderRole.faculty
            : UploaderRole.cr,
        uploaderName: _profile.fullName,
        courseCode: code,
        storagePath: storagePath,
        fileUrl: fileUrl,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<({String? error, int count})> addAssetsBatch(
    List<NewAssetInput> inputs,
  ) async {
    var count = 0;
    for (final inp in inputs) {
      final err = await addAsset(inp);
      if (err != null) return (error: err, count: count);
      count += 1;
    }
    return (error: null, count: count);
  }

  Future<String?> updateAsset(String id, NewAssetInput input) async {
    try {
      final code = resolveCourseCodeFallback(input.subject, classSubjects);
      String? storagePath;
      String? fileUrl;
      if (input.pickedFile != null && input.pickedFile!.bytes != null) {
        final uploaded = await _academic.uploadStorageBytes(
          courseCode: code,
          fileName: input.pickedFile!.name,
          bytes: Uint8List.fromList(input.pickedFile!.bytes!),
          contentType:
              input.pickedFile!.mimeType ??
              inferMimeTypeFromAsset(input.fileType, input.pickedFile!.name),
        );
        storagePath = uploaded.storagePath;
        fileUrl = uploaded.fileUrl;
      }
      await _academic.updateAsset(
        id,
        input: input,
        courseCode: code,
        storagePath: storagePath,
        fileUrl: fileUrl,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> deleteAsset(String id) async {
    try {
      AssetItem? found;
      for (final a in _assets) {
        if (a.id == id) found = a;
      }
      await _academic.deleteAsset(id, storagePath: found?.storagePath);
      await offlineAssets.removeCachedAssetFile(id);
      _assets = _assets.where((a) => a.id != id).toList();
      notifyListeners();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  // Course & Reminder Prefs
  Future<void> toggleCourseAlert(String courseCode) async {
    final current = _courseAlerts[courseCode] ?? true;
    final nextMap = Map<String, bool>.from(_courseAlerts);
    nextMap[courseCode] = !current;
    _courseAlerts = nextMap;
    notifyListeners();
    await _rescheduleAlerts();
    final uid = _session?.user.id;
    if (uid != null) {
      try {
        await _academic.updateProfileField(uid, {'course_alerts': nextMap});
      } catch (_) {}
    }
  }

  Future<void> setAllCourseAlerts(bool enabled) async {
    final nextMap = Map<String, bool>.from(_courseAlerts);
    for (final c in classSubjects) {
      nextMap[c.code] = enabled;
    }
    _courseAlerts = nextMap;
    notifyListeners();
    await _rescheduleAlerts();
    final uid = _session?.user.id;
    if (uid != null) {
      try {
        await _academic.updateProfileField(uid, {'course_alerts': nextMap});
      } catch (_) {}
    }
  }

  Future<void> updateReminderPrefs(ReminderPrefs next) async {
    _reminderPrefs = next;
    notifyListeners();
    await notifications.saveDeviceSoundPrefs(next);
    await _rescheduleAlerts();
    final uid = _session?.user.id;
    if (uid != null) {
      try {
        await _academic.updateProfileField(uid, {
          'reminder_prefs': next.toJson(),
        });
      } catch (_) {}
      unawaited(_registerPushTokenIfPossible(uid));
    }
  }

  /// Updates the user's customized avatar locally, in cache, and in Supabase.
  Future<String?> updateAvatarConfig(AvatarConfig next) async {
    final prevProfile = _profile;
    final prevMembers = _roomMembers;
    final uid = _session?.user.id ?? _profile.id;

    _profile = _profile.copyWith(avatarConfig: next);
    _roomMembers = _roomMembers
        .map((m) => m.id == uid ? m.copyWith(avatarConfig: next) : m)
        .toList();
    notifyListeners();

    if (_session != null) {
      await _writeSnapshotToCache(_session!.user.id);
      try {
        await _academic.updateProfileField(_session!.user.id, {
          'avatar_config': next.toJson(),
        });
        return null;
      } catch (err) {
        if (isSchemaMissingError(err)) {
          return 'Avatar updated locally. Run upgrade_v26_avatars_and_dms.sql on Supabase to sync across devices.';
        }
        _profile = prevProfile;
        _roomMembers = prevMembers;
        notifyListeners();
        await _writeSnapshotToCache(_session!.user.id);
        return extractErrorInfo(err).message;
      }
    }
    return null;
  }

  // Rooms, Subjects, Participants, Popups, Updates
  Future<String?> createRoom({
    required String roomName,
    required String semesterBadge,
    required String secretCode,
    String university = '',
    String department = '',
    String section = '',
    String classTeacher = '',
  }) async {
    final uid = _session?.user.id;
    if (uid == null) return 'Sign in required.';
    try {
      final created = await _academic.createRoom(
        roomName: roomName,
        semesterBadge: semesterBadge,
        secretCode: secretCode,
        createdBy: uid,
        university: university,
        department: department,
        section: section,
        classTeacher: classTeacher,
      );
      // Pre-initialize clean section-aware timetable config with room's real Class Teacher
      try {
        final initialMeta = RoomTimetableMeta.forRoom(created).copyWith(
          classTeacher: classTeacher.trim().isNotEmpty
              ? classTeacher.trim()
              : created.classTeacher.trim(),
        );
        final savedMeta = await _academic.upsertRoomTimetableMeta(
          initialMeta,
          updatedBy: uid,
        );
        _timetableMetaByRoom[created.id] = savedMeta;
      } catch (_) {}
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> updateRoomCode(
    String roomId,
    String nextCode, [
    String? nextName,
  ]) => updateRoomDetails(
    roomId: roomId,
    secretCode: nextCode,
    roomName: nextName,
  );

  Future<String?> updateRoomDetails({
    required String roomId,
    required String secretCode,
    String? roomName,
    String? semesterBadge,
    String? university,
    String? department,
    String? section,
    String? classTeacher,
  }) async {
    try {
      final uid = _session?.user.id;
      final previousRoom = _rooms.cast<ClassRoom?>().firstWhere(
        (r) => r?.id == roomId,
        orElse: () => null,
      );
      final updated = await _academic.updateRoomDetails(
        roomId: roomId,
        secretCode: secretCode,
        roomName: roomName,
        semesterBadge: semesterBadge,
        university: university,
        department: department,
        section: section,
        classTeacher: classTeacher,
      );
      _rooms = _rooms.map((r) => r.id == roomId ? updated : r).toList();

      // Keep the room's timetable metadata synced with room details & class teacher
      try {
        final remoteTt =
            _timetableMetaByRoom[roomId] ??
            (await _academic.fetchRoomTimetable(roomId)).meta;
        final baseMeta = remoteTt ?? RoomTimetableMeta.forRoom(updated);
        final nextTeacher = classTeacher != null
            ? classTeacher.trim()
            : (updated.classTeacher.isNotEmpty
                  ? updated.classTeacher
                  : baseMeta.classTeacher);
        final sectionChanged =
            section != null &&
            previousRoom != null &&
            previousRoom.section.trim().toUpperCase() !=
                updated.section.trim().toUpperCase();
        final syncedMeta = baseMeta.copyWith(
          semesterLabel: updated.semesterBadge.isNotEmpty
              ? updated.semesterBadge
              : baseMeta.semesterLabel,
          departmentName: updated.institutionLine.isNotEmpty
              ? updated.institutionLine
              : updated.roomName,
          classTeacher: nextTeacher,
          batches: (sectionChanged || remoteTt == null)
              ? updated.defaultBatchesFromSection
              : baseMeta.batches,
        );
        final savedMeta = await _academic.upsertRoomTimetableMeta(
          syncedMeta,
          updatedBy: uid,
        );
        _timetableMetaByRoom[roomId] = savedMeta;
      } catch (_) {}

      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> deleteRoom(String roomId) async {
    try {
      await _academic.deleteRoom(roomId);
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> addSubject({
    required String subject,
    required String code,
    required String shortLabel,
    required String instructor,
    String? roomId,
  }) async {
    final uid = _session?.user.id;
    if (uid == null) return 'Sign in required.';
    try {
      await _academic.createSubject(
        subject: subject,
        code: code,
        shortLabel: shortLabel,
        instructor: instructor,
        createdBy: uid,
        roomId: roomId,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> updateSubject(
    String id, {
    required String subject,
    required String code,
    required String shortLabel,
    required String instructor,
  }) async {
    try {
      await _academic.updateSubject(
        id,
        subject: subject,
        code: code,
        shortLabel: shortLabel,
        instructor: instructor,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> deleteSubject(String id) async {
    try {
      await _academic.deleteSubject(id);
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> updateParticipantRole(
    String participantId,
    UserRole nextRole,
  ) async {
    try {
      await _academic.updateParticipantRole(participantId, nextRole);
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> assignParticipantRoom(
    String participantId,
    String roomId,
  ) async {
    try {
      await _academic.assignParticipantRoom(participantId, roomId);
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> updateParticipantDetails(
    String participantId, {
    required String fullName,
    required String rollNumber,
    required String email,
    String? password,
    String? roomId,
    UserRole? role,
  }) async {
    try {
      await _academic.adminUpdateUserDetails(
        targetUid: participantId,
        fullName: fullName,
        rollNumber: rollNumber,
        email: email,
        password: password,
        roomId: roomId,
        role: role,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> removeParticipant(String participantId) async {
    try {
      await _academic.deleteUserAccount(participantId);
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  // Popups & Updates
  void previewAdminPopup(AdminPopupMessage popup) {
    _activeAdminPopup = popup;
    notifyListeners();
  }

  Future<void> dismissAdminPopup([bool persistDismissal = true]) async {
    final current = _activeAdminPopup;
    _activeAdminPopup = null;
    notifyListeners();
    if (persistDismissal && current != null) {
      final uid = _session?.user.id ?? _profile.id;
      await _cache.addDismissedPopupId(uid, current.id);
    }
  }

  Future<String?> publishAdminPopup({
    required String title,
    required String message,
    required AdminPopupSeverity severity,
    String? targetRoomId,
    String? targetUserId,
    String? actionLabel,
    String? actionUrl,
    PickedFilePayload? pickedImage,
  }) async {
    final uid = _session?.user.id;
    if (uid == null) return 'Sign in required.';
    try {
      String? imageUrl;
      String? imageStoragePath;
      if (pickedImage != null && pickedImage.bytes != null) {
        final uploaded = await _academic.uploadStorageBytes(
          courseCode: 'POPUPS',
          fileName: pickedImage.name,
          bytes: Uint8List.fromList(pickedImage.bytes!),
          contentType: pickedImage.mimeType ?? 'image/jpeg',
        );
        imageUrl = uploaded.fileUrl;
        imageStoragePath = uploaded.storagePath;
      }
      await _academic.createAdminPopup(
        title: title,
        message: message,
        severity: severity,
        createdBy: uid,
        targetRoomId: _role == UserRole.admin ? targetRoomId : _profile.roomId,
        targetUserId: _role == UserRole.admin ? targetUserId : null,
        actionLabel: actionLabel,
        actionUrl: actionUrl,
        imageUrl: imageUrl,
        imageStoragePath: imageStoragePath,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> deleteAdminPopup(
    String popupId, {
    String source = 'popups',
    String? imageStoragePath,
  }) async {
    try {
      await _academic.deleteAdminPopup(
        popupId,
        source: source,
        imageStoragePath: imageStoragePath,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  void openPatchUpdate(AppPatchUpdate update) {
    _activePatchUpdate = update;
    notifyListeners();
  }

  Future<void> dismissPatchUpdate([bool persistDismissal = true]) async {
    final current = _activePatchUpdate;
    _activePatchUpdate = null;
    notifyListeners();
    if (persistDismissal && current != null) {
      await _cache.setDismissedUpdateId(current.id);
    }
  }

  Future<String?> publishAppUpdate({
    required String versionLabel,
    required String title,
    required String message,
    required String downloadUrl,
  }) async {
    final uid = _session?.user.id;
    if (uid == null) return 'Sign in required.';
    try {
      await _academic.publishAppUpdate(
        versionLabel: versionLabel,
        title: title,
        message: message,
        downloadUrl: downloadUrl,
        createdBy: uid,
      );
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  Future<String?> deleteAppUpdate(String updateId) async {
    try {
      await _academic.deleteAppUpdate(updateId);
      await refreshRemoteData();
      return null;
    } catch (err) {
      return extractErrorInfo(err).message;
    }
  }

  // Reliability & APK Updater
  Future<ReliabilityPermissionStatus> refreshReliabilityStatus([
    bool autoOpenIfNeeded = false,
  ]) async {
    _checkingReliability = true;
    notifyListeners();
    final status = await _reliability.getReliabilityStatus();
    _reliabilityStatus = status;
    _checkingReliability = false;
    if (autoOpenIfNeeded && !status.allCriticalAllowed && !kIsWeb) {
      final snoozeUntil = await _cache.getReliabilityPromptSnoozedUntil();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (snoozeUntil == null || nowMs > snoozeUntil) {
        _reliabilityPromptVisible = true;
      }
    }
    notifyListeners();
    return status;
  }

  Future<void> openReliabilityPrompt() async {
    await refreshReliabilityStatus(false);
    _reliabilityPromptVisible = true;
    notifyListeners();
  }

  Future<void> requestReliabilityPermission(String target) async {
    if (target == 'notifications' ||
        (target == 'next' &&
            !(_reliabilityStatus?.notificationsAllowed ?? false))) {
      final granted = await notifications.requestPermission();
      if (!granted) {
        await _reliability.openNotificationSettings();
      } else if (_session != null) {
        unawaited(_registerPushTokenIfPossible(_session!.user.id));
      }
    } else if (target == 'exact-alarm' ||
        (target == 'next' &&
            !(_reliabilityStatus?.exactAlarmsAllowed ?? false))) {
      await _reliability.requestExactAlarmPermission();
    } else if (target == 'autostart') {
      await _reliability.openAutoStartSettings();
    }
    await refreshReliabilityStatus(false);
  }

  Future<void> dismissReliabilityPrompt([int snoozeHours = 24]) async {
    _reliabilityPromptVisible = false;
    notifyListeners();
    if (snoozeHours > 0) {
      final until =
          DateTime.now().millisecondsSinceEpoch + snoozeHours * 3600000;
      await _cache.setReliabilityPromptSnoozedUntil(until);
    }
  }

  Future<void> sendTestPhoneAlert() async {
    await notifications.sendImmediatePhoneAlert(
      title: 'Samay Test Alert',
      body: 'Phone notifications and your selected chime are working.',
      prefs: _reminderPrefs,
      bypassQuietHours: true,
    );
    showToast('Test phone alert dispatched');
  }

  Future<void> openBatteryWhitelistSettings() async {
    await _reliability.openAutoStartSettings();
  }

  Future<void> syncHomeWidgetSnapshot() async {
    if (!homeWidget.isSupported) return;
    try {
      final uid = _session?.user.id ?? _profile.id;
      final attSnap = _isAuthenticated
          ? await attendanceCache.readAttendanceSnapshot(uid)
          : null;
      final payload = buildHomeWidgetPayloadJson(
        signedIn: _isAuthenticated,
        deadlines: _isAuthenticated ? _deadlines : const [],
        attendanceSnapshot: attSnap,
        timetableMeta: _isAuthenticated ? effectiveTimetableMeta : null,
        timetableSlots: _isAuthenticated ? timetableSlots : const [],
        preferredBatch: _preferredBatch,
      );
      await homeWidget.updateWidgetSnapshot(payload);
    } catch (_) {}
  }

  Future<String?> consumePendingWidgetLaunchRoute() async {
    return homeWidget.consumeLaunchRoute();
  }

  Future<void> pinHomeScreenWidget() async {
    await syncHomeWidgetSnapshot();
    final res = await homeWidget.requestPinWidget(widgetType: 'summary');
    if (res == 'pinned') {
      showToast('Confirm adding Samay Summary widget on your launcher');
    } else if (res == 'unsupported') {
      showToast('Long-press your home screen -> Widgets -> Samay to add');
    } else {
      showToast('Could not pin widget directly. Add via Launcher -> Widgets.');
    }
  }

  Future<void> pinTimetableHomeScreenWidget() async {
    await syncHomeWidgetSnapshot();
    final res = await homeWidget.requestPinWidget(widgetType: 'timetable');
    if (res == 'pinned') {
      showToast('Confirm adding Samay Timetable widget on your launcher');
    } else if (res == 'unsupported') {
      showToast('Long-press your home screen -> Widgets -> Samay to add');
    } else {
      showToast('Could not pin widget directly. Add via Launcher -> Widgets.');
    }
  }

  Future<void> checkForUpdatesInBackground({bool force = false}) async {
    if (kIsWeb || _bgUpdateCheckInFlight || !connectivity.isOnline) return;
    if (_otaStage == OtaUpdateStage.downloading || _shouldShowUpdateScreen) {
      return;
    }
    final now = DateTime.now();
    if (!force &&
        _lastBgUpdateCheckAt != null &&
        now.difference(_lastBgUpdateCheckAt!) < const Duration(minutes: 3)) {
      return;
    }
    _bgUpdateCheckInFlight = true;
    _lastBgUpdateCheckAt = now;
    try {
      final updates = await _academic.fetchAppUpdates();
      if (updates.isEmpty) return;
      _appUpdates = updates;
      final latest = updates.first;
      final isNewer = isRemoteUpdateNewer(
        latest.versionLabel,
        installedVersion: _installedAppVersion,
        installedBuildCode: _installedBuildCode,
      );
      if (isNewer) {
        final prevPendingId = _pendingApkUpdate?.id;
        _pendingApkUpdate = latest;
        unawaited(_notifyAppUpdateOnce(latest));
        final dismissedUpdate = await _cache.getDismissedUpdateId();
        if (dismissedUpdate != latest.id) {
          _activePatchUpdate = latest;
          notifyListeners();
        } else if (prevPendingId != latest.id) {
          notifyListeners();
        }
      } else if (_pendingApkUpdate != null) {
        _pendingApkUpdate = null;
        _activePatchUpdate = null;
        notifyListeners();
      }
    } catch (_) {
    } finally {
      _bgUpdateCheckInFlight = false;
    }
  }

  Future<void> _notifyAppUpdateOnce(AppPatchUpdate latest) async {
    if (kIsWeb) return;
    try {
      final sp = await SharedPreferences.getInstance();
      final key = 'samay:notified-apk-update:${latest.versionLabel.trim()}';
      if (sp.getBool(key) == true) return;
      await sp.setBool(key, true);
      await notifications.sendImmediatePhoneAlert(
        title: 'App Update ${latest.versionLabel}: ${latest.title}',
        body: latest.message,
        prefs: _reminderPrefs,
        dedupKey: 'app-update:${latest.id}',
        bypassQuietHours: true,
        channelIdOverride: 'app-updates',
        routePayload: '/app-update',
      );
    } catch (_) {}
  }

  Future<void> onAppResumedFromBackground() async {
    if (!kIsWeb && (_waitingInstallPermissionResume || _apkNeedsPermission)) {
      final allowed = await apkUpdater.canInstallUnknownApps();
      if (allowed) {
        _apkNeedsPermission = false;
        _waitingInstallPermissionResume = false;
        notifyListeners();
        if (_apkDownloadedFilePath != null) {
          await installReadyApkNow();
        } else if (_apkUpdateTarget != null) {
          await startApkUpdateInstall(_apkUpdateTarget!);
        }
        return;
      }
    }
    unawaited(syncHomeWidgetSnapshot());
    unawaited(checkForUpdatesInBackground());
  }

  Future<void> startApkUpdateInstall(AppPatchUpdate update) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final allowed = await apkUpdater.canInstallUnknownApps();
      if (!allowed) {
        _apkUpdateTarget = update;
        _otaTargetVersion = update.versionLabel;
        _activePatchUpdate = null;
        _apkNeedsPermission = true;
        _waitingInstallPermissionResume = true;
        _otaStage = OtaUpdateStage.ready;
        _otaProgress = 0;
        _otaError = null;
        _shouldShowUpdateScreen = true;
        notifyListeners();
        await apkUpdater.openInstallUnknownAppsSettings();
        return;
      }
    }

    _apkUpdateTarget = update;
    _otaTargetVersion = update.versionLabel;
    _activePatchUpdate = null;
    _otaStage = OtaUpdateStage.downloading;
    _otaProgress = 0;
    _otaError = null;
    _apkNeedsPermission = false;
    _waitingInstallPermissionResume = false;
    _shouldShowUpdateScreen = true;
    notifyListeners();

    final res = await apkUpdater.downloadAndInstallApk(
      update.downloadUrl,
      versionLabel: update.versionLabel,
      onProgress: (p) {
        _otaProgress = p;
        notifyListeners();
      },
    );
    _apkDownloadedFilePath = res.filePath;
    if (res.status == 'installer_launched') {
      _otaStage = OtaUpdateStage.ready;
      _otaProgress = 1.0;
    } else if (res.status == 'permission_required') {
      _apkNeedsPermission = true;
      _waitingInstallPermissionResume = true;
      _otaStage = OtaUpdateStage.ready;
      notifyListeners();
      await apkUpdater.openInstallUnknownAppsSettings();
      return;
    } else {
      _otaStage = OtaUpdateStage.error;
      _otaError = res.error ?? 'Could not download or launch APK installer.';
    }
    notifyListeners();
  }

  Future<void> installReadyApkNow() async {
    if (_apkDownloadedFilePath == null) return;
    final res = await apkUpdater.installDownloadedApkFile(
      _apkDownloadedFilePath!,
    );
    if (res.status == 'permission_required') {
      _apkNeedsPermission = true;
      _waitingInstallPermissionResume = true;
      notifyListeners();
      await apkUpdater.openInstallUnknownAppsSettings();
    } else if (res.status == 'error') {
      _otaStage = OtaUpdateStage.error;
      _otaError = res.error;
      notifyListeners();
    }
  }

  Future<void> openApkInstallPermissionSettings() async {
    _waitingInstallPermissionResume = true;
    await apkUpdater.openInstallUnknownAppsSettings();
  }

  Future<void> checkForAppUpdatesManual() async {
    _otaStage = OtaUpdateStage.checking;
    _otaError = null;
    notifyListeners();
    if (_session != null) {
      await refreshRemoteData();
    } else {
      _appUpdates = await _academic.fetchAppUpdates();
      if (_appUpdates.isNotEmpty) {
        final latest = _appUpdates.first;
        final isNewer = isRemoteUpdateNewer(
          latest.versionLabel,
          installedVersion: _installedAppVersion,
          installedBuildCode: _installedBuildCode,
        );
        if (isNewer && !kIsWeb) {
          _pendingApkUpdate = latest;
          _activePatchUpdate = latest;
        }
      }
    }
    if (_pendingApkUpdate != null) {
      await startApkUpdateInstall(_pendingApkUpdate!);
    } else {
      _otaStage = OtaUpdateStage.upToDate;
      showToast('Samay v$_installedAppVersion is up to date');
      notifyListeners();
    }
  }

  void dismissUpdateScreen() {
    _shouldShowUpdateScreen = false;
    _waitingInstallPermissionResume = false;
    _otaStage = OtaUpdateStage.idle;
    notifyListeners();
  }

  @override
  void dispose() {
    connectivity.removeListener(_connectivityListener);
    _authSub?.cancel();
    notifications.disposeListeners();
    _teardownRealtime();
    _stopPeriodicTimers();
    _bgUpdateTimer?.cancel();
    _toastTimer?.cancel();
    super.dispose();
  }
}
