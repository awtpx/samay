import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/academic_models.dart';
import '../../domain/models/timetable_models.dart';
import 'device_reliability_service.dart';

class AuthVaultRecord {
  const AuthVaultRecord({
    required this.userId,
    required this.email,
    this.password,
    this.accessToken,
    this.refreshToken,
    this.expiresAt,
    required this.savedAt,
  });

  final String userId;
  final String email;
  final String? password;
  final String? accessToken;
  final String? refreshToken;
  final int? expiresAt;
  final int savedAt;

  factory AuthVaultRecord.fromJson(Map<String, dynamic> json) =>
      AuthVaultRecord(
        userId: json['userId']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        password: json['password']?.toString(),
        accessToken: json['accessToken']?.toString(),
        refreshToken: json['refreshToken']?.toString(),
        expiresAt: (json['expiresAt'] as num?)?.toInt(),
        savedAt: (json['savedAt'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson({bool stripSecrets = false}) => {
    'userId': userId,
    'email': email,
    if (!stripSecrets && password != null) 'password': password,
    if (!stripSecrets && accessToken != null) 'accessToken': accessToken,
    if (!stripSecrets && refreshToken != null) 'refreshToken': refreshToken,
    if (expiresAt != null) 'expiresAt': expiresAt,
    'savedAt': savedAt,
  };
}

class PendingAvatarRecord {
  const PendingAvatarRecord({
    required this.avatarConfig,
    this.userId = '',
    this.email = '',
    required this.savedAt,
  });

  final AvatarConfig avatarConfig;
  final String userId;
  final String email;
  final int savedAt;

  bool matches({String? userId, String? email}) {
    final targetId = (userId ?? '').trim();
    final targetEmail = (email ?? '').trim().toLowerCase();
    final savedId = this.userId.trim();
    final savedEmail = this.email.trim().toLowerCase();

    if (savedId.isNotEmpty && targetId.isNotEmpty && savedId == targetId) {
      return true;
    }
    if (savedEmail.isNotEmpty &&
        targetEmail.isNotEmpty &&
        savedEmail == targetEmail) {
      return true;
    }
    return false;
  }

  factory PendingAvatarRecord.fromJson(Map<String, dynamic> json) =>
      PendingAvatarRecord(
        avatarConfig: AvatarConfig.fromJson(json['avatarConfig']),
        userId: json['userId']?.toString() ?? '',
        email: (json['email']?.toString() ?? '').trim().toLowerCase(),
        savedAt: (json['savedAt'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
    'avatarConfig': avatarConfig.toJson(),
    if (userId.trim().isNotEmpty) 'userId': userId.trim(),
    if (email.trim().isNotEmpty) 'email': email.trim().toLowerCase(),
    'savedAt': savedAt,
  };
}

class PendingDeadlineCompletion {
  const PendingDeadlineCompletion({
    required this.deadlineId,
    required this.completed,
    required this.updatedAt,
  });

  final String deadlineId;
  final bool completed;
  final int updatedAt;

  factory PendingDeadlineCompletion.fromJson(Map<String, dynamic> json) =>
      PendingDeadlineCompletion(
        deadlineId: json['deadlineId']?.toString() ?? '',
        completed: json['completed'] == true,
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
    'deadlineId': deadlineId,
    'completed': completed,
    'updatedAt': updatedAt,
  };
}

class CachedAppSnapshot {
  const CachedAppSnapshot({
    required this.userId,
    required this.profile,
    required this.role,
    required this.courseAlerts,
    required this.reminderPrefs,
    required this.deadlines,
    required this.assets,
    required this.subjects,
    required this.rooms,
    required this.participants,
    required this.roomMembers,
    this.dmConversations = const [],
    this.timetableMeta,
    this.timetableSlots = const [],
    this.timetableMetaByRoom = const {},
    this.timetableSlotsByRoom = const {},
    this.latestPatchUpdate,
    required this.savedAt,
  });

  final String userId;
  final UserProfileRecord profile;
  final UserRole role;
  final Map<String, bool> courseAlerts;
  final ReminderPrefs reminderPrefs;
  final List<DeadlineItem> deadlines;
  final List<AssetItem> assets;
  final List<CourseInfo> subjects;
  final List<ClassRoom> rooms;
  final List<RoomParticipant> participants;
  final List<RoomMember> roomMembers;
  final List<DmConversation> dmConversations;
  final RoomTimetableMeta? timetableMeta;
  final List<TimetableSlot> timetableSlots;
  final Map<String, RoomTimetableMeta> timetableMetaByRoom;
  final Map<String, List<TimetableSlot>> timetableSlotsByRoom;
  final AppPatchUpdate? latestPatchUpdate;
  final int savedAt;

  factory CachedAppSnapshot.fromJson(Map<String, dynamic> json) {
    final alertsRaw = json['courseAlerts'];
    final alerts = <String, bool>{};
    if (alertsRaw is Map) {
      for (final e in alertsRaw.entries) {
        alerts[e.key.toString()] = e.value == true;
      }
    }
    return CachedAppSnapshot(
      userId: json['userId']?.toString() ?? '',
      profile: UserProfileRecord.fromJson(
        Map<String, dynamic>.from(json['profile'] as Map? ?? const {}),
      ),
      role: UserRole.fromWire(json['role']?.toString()),
      courseAlerts: alerts,
      reminderPrefs: ReminderPrefs.fromJson(
        json['reminderPrefs'] is Map
            ? Map<String, dynamic>.from(json['reminderPrefs'] as Map)
            : null,
      ),
      deadlines: (json['deadlines'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => DeadlineItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      assets: (json['assets'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => AssetItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      subjects: (json['subjects'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => CourseInfo.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      rooms: (json['rooms'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => ClassRoom.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      participants: (json['participants'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => RoomParticipant.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      roomMembers: (json['roomMembers'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => RoomMember.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      dmConversations: (json['dmConversations'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => DmConversation.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      timetableMeta: json['timetableMeta'] is Map<dynamic, dynamic>
          ? RoomTimetableMeta.fromJson(
              Map<String, dynamic>.from(
                json['timetableMeta'] as Map<dynamic, dynamic>,
              ),
            )
          : null,
      timetableSlots: (json['timetableSlots'] as List<dynamic>? ?? const [])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => TimetableSlot.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      timetableMetaByRoom: _parseTimetableMetaByRoom(
        json['timetableMetaByRoom'],
      ),
      timetableSlotsByRoom: _parseTimetableSlotsByRoom(
        json['timetableSlotsByRoom'],
      ),
      latestPatchUpdate: json['latestPatchUpdate'] is Map<dynamic, dynamic>
          ? AppPatchUpdate.fromJson(
              Map<String, dynamic>.from(
                json['latestPatchUpdate'] as Map<dynamic, dynamic>,
              ),
            )
          : null,
      savedAt: (json['savedAt'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, RoomTimetableMeta> _parseTimetableMetaByRoom(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <String, RoomTimetableMeta>{};
    for (final entry in raw.entries) {
      if (entry.value is Map) {
        out[entry.key.toString()] = RoomTimetableMeta.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    return out;
  }

  static Map<String, List<TimetableSlot>> _parseTimetableSlotsByRoom(
    dynamic raw,
  ) {
    if (raw is! Map) return const {};
    final out = <String, List<TimetableSlot>>{};
    for (final entry in raw.entries) {
      if (entry.value is List) {
        out[entry.key.toString()] = (entry.value as List)
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => TimetableSlot.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    }
    return out;
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'profile': profile.toJson(),
    'role': role.wireValue,
    'courseAlerts': courseAlerts,
    'reminderPrefs': reminderPrefs.toJson(),
    'deadlines': deadlines.map((e) => e.toJson()).toList(),
    'assets': assets.map((e) => e.toJson()).toList(),
    'subjects': subjects.map((e) => e.toJson()).toList(),
    'rooms': rooms.map((e) => e.toJson()).toList(),
    'participants': participants.map((e) => e.toJson()).toList(),
    'roomMembers': roomMembers.map((e) => e.toJson()).toList(),
    'dmConversations': dmConversations.map((e) => e.toJson()).toList(),
    if (timetableMeta != null) 'timetableMeta': timetableMeta!.toJson(),
    if (timetableSlots.isNotEmpty)
      'timetableSlots': timetableSlots.map((e) => e.toJson()).toList(),
    if (timetableMetaByRoom.isNotEmpty)
      'timetableMetaByRoom': {
        for (final e in timetableMetaByRoom.entries) e.key: e.value.toJson(),
      },
    if (timetableSlotsByRoom.isNotEmpty)
      'timetableSlotsByRoom': {
        for (final e in timetableSlotsByRoom.entries)
          e.key: e.value.map((s) => s.toJson()).toList(),
      },
    if (latestPatchUpdate != null)
      'latestPatchUpdate': latestPatchUpdate!.toJson(),
    'savedAt': savedAt,
  };
}

class CacheService {
  CacheService({required DeviceReliabilityService reliability})
    : _reliability = reliability;

  final DeviceReliabilityService _reliability;

  static const String _uiCachePrefix = 'academics-hub:ui-cache:v1:';
  static const String _lastUserIdKey = 'academics-hub:last-active-user-id:v1';
  static const String _authVaultKey = 'academics-hub:auth-vault:v1';
  static const String _dismissedPatchKey =
      'academics-hub:dismissed-patch-id:v1';
  static const String _reliabilitySnoozeKey =
      'academics-hub:reliability-snooze-until:v1';
  static const String _dismissedPopupsPrefix =
      'academics-hub:dismissed-popups:v1:';
  static const String _pendingCompletionsPrefix =
      'academics-hub:pending-completions:v1:';
  static const String _pendingAvatarKey = 'academics-hub:pending-avatar-v1';
  static const String _encryptedPrefix = 'enc:';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<CachedAppSnapshot?> readCachedAppState(String userId) async {
    if (userId.trim().isEmpty) return null;
    try {
      final prefs = await _prefs;
      final raw = prefs.getString('$_uiCachePrefix$userId');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return CachedAppSnapshot.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeCachedAppState(
    String userId,
    CachedAppSnapshot snapshot,
  ) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await _prefs;
      await prefs.setString(
        '$_uiCachePrefix$userId',
        jsonEncode(snapshot.toJson()),
      );
      await prefs.setString(_lastUserIdKey, userId);
    } catch (_) {}
  }

  Future<void> clearCachedAppState(String userId) async {
    try {
      final prefs = await _prefs;
      if (userId.isNotEmpty) {
        await prefs.remove('$_uiCachePrefix$userId');
      }
      await prefs.remove(_lastUserIdKey);
    } catch (_) {}
  }

  Future<String?> readLastActiveUserId() async {
    try {
      final prefs = await _prefs;
      final id = prefs.getString(_lastUserIdKey);
      return (id != null && id.trim().isNotEmpty) ? id.trim() : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeLastActiveUserId(String userId) async {
    try {
      final prefs = await _prefs;
      await prefs.setString(_lastUserIdKey, userId);
    } catch (_) {}
  }

  Future<void> clearLastActiveUserId() async {
    try {
      final prefs = await _prefs;
      await prefs.remove(_lastUserIdKey);
    } catch (_) {}
  }

  Future<void> writeAuthVaultRecord(AuthVaultRecord record) async {
    try {
      final prefs = await _prefs;
      final jsonStr = jsonEncode(record.toJson(stripSecrets: kIsWeb));
      if (!kIsWeb) {
        final encrypted = await _reliability.encryptSecret(jsonStr);
        if (encrypted != null && encrypted.isNotEmpty) {
          await prefs.setString(_authVaultKey, '$_encryptedPrefix$encrypted');
          return;
        }
      }
      await prefs.setString(_authVaultKey, jsonStr);
    } catch (_) {}
  }

  Future<AuthVaultRecord?> readAuthVaultRecord() async {
    try {
      final prefs = await _prefs;
      final raw = prefs.getString(_authVaultKey);
      if (raw == null || raw.isEmpty) return null;

      String jsonStr = raw;
      if (raw.startsWith(_encryptedPrefix)) {
        final decrypted = await _reliability.decryptSecret(
          raw.substring(_encryptedPrefix.length),
        );
        if (decrypted == null || decrypted.isEmpty) {
          await prefs.remove(_authVaultKey);
          return null;
        }
        jsonStr = decrypted;
      }

      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map<String, dynamic>) return null;
      final rec = AuthVaultRecord.fromJson(decoded);
      if (!kIsWeb && !raw.startsWith(_encryptedPrefix)) {
        await writeAuthVaultRecord(rec);
      }
      return rec;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAuthVaultRecord() async {
    try {
      final prefs = await _prefs;
      await prefs.remove(_authVaultKey);
    } catch (_) {}
  }

  Future<String?> getDismissedUpdateId() async {
    final prefs = await _prefs;
    return prefs.getString(_dismissedPatchKey);
  }

  Future<void> setDismissedUpdateId(String updateId) async {
    final prefs = await _prefs;
    await prefs.setString(_dismissedPatchKey, updateId);
  }

  Future<int?> getReliabilityPromptSnoozedUntil() async {
    final prefs = await _prefs;
    return prefs.getInt(_reliabilitySnoozeKey);
  }

  Future<void> setReliabilityPromptSnoozedUntil(int untilMs) async {
    final prefs = await _prefs;
    await prefs.setInt(_reliabilitySnoozeKey, untilMs);
  }

  Future<Set<String>> getDismissedPopupIds(String userId) async {
    if (userId.isEmpty) return <String>{};
    try {
      final prefs = await _prefs;
      final list = prefs.getStringList('$_dismissedPopupsPrefix$userId');
      return list?.toSet() ?? <String>{};
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> addDismissedPopupId(String userId, String popupId) async {
    if (userId.isEmpty || popupId.isEmpty) return;
    try {
      final prefs = await _prefs;
      final existing = (await getDismissedPopupIds(userId)).toList();
      if (!existing.contains(popupId)) {
        existing.add(popupId);
      }
      final trimmed = existing.length > 60
          ? existing.sublist(existing.length - 60)
          : existing;
      await prefs.setStringList('$_dismissedPopupsPrefix$userId', trimmed);
    } catch (_) {}
  }

  Future<List<PendingDeadlineCompletion>> readPendingCompletions(
    String userId,
  ) async {
    if (userId.isEmpty) return const [];
    try {
      final prefs = await _prefs;
      final raw = prefs.getString('$_pendingCompletionsPrefix$userId');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (e) => PendingDeadlineCompletion.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> upsertPendingCompletion(
    String userId,
    String deadlineId,
    bool completed,
  ) async {
    if (userId.isEmpty) return;
    final list = (await readPendingCompletions(userId)).toList();
    list.removeWhere((e) => e.deadlineId == deadlineId);
    list.add(
      PendingDeadlineCompletion(
        deadlineId: deadlineId,
        completed: completed,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    final prefs = await _prefs;
    await prefs.setString(
      '$_pendingCompletionsPrefix$userId',
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> removePendingCompletions(
    String userId,
    List<String> deadlineIds,
  ) async {
    if (userId.isEmpty || deadlineIds.isEmpty) return;
    final removeSet = deadlineIds.toSet();
    final list = (await readPendingCompletions(userId))
        .where((e) => !removeSet.contains(e.deadlineId))
        .toList();
    final prefs = await _prefs;
    await prefs.setString(
      '$_pendingCompletionsPrefix$userId',
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
  }

  List<DeadlineItem> applyPendingCompletions(
    List<DeadlineItem> items,
    List<PendingDeadlineCompletion> pending,
  ) {
    if (pending.isEmpty) return items;
    final map = {for (final p in pending) p.deadlineId: p.completed};
    return items
        .map(
          (d) => map.containsKey(d.id) ? d.copyWith(completed: map[d.id]!) : d,
        )
        .toList();
  }

  Future<void> writePendingAvatar({
    required AvatarConfig config,
    String? userId,
    String? email,
  }) async {
    final cleanId = (userId ?? '').trim();
    final cleanEmail = (email ?? '').trim().toLowerCase();
    if (cleanId.isEmpty && cleanEmail.isEmpty) return;
    final record = PendingAvatarRecord(
      avatarConfig: config,
      userId: cleanId,
      email: cleanEmail,
      savedAt: DateTime.now().millisecondsSinceEpoch,
    );
    final prefs = await _prefs;
    await prefs.setString(_pendingAvatarKey, jsonEncode(record.toJson()));
  }

  Future<PendingAvatarRecord?> readPendingAvatar() async {
    try {
      final prefs = await _prefs;
      final raw = prefs.getString(_pendingAvatarKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return PendingAvatarRecord.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearPendingAvatar() async {
    final prefs = await _prefs;
    await prefs.remove(_pendingAvatarKey);
  }

  /// Flushes a stored pending avatar matching [userId] or [email] via
  /// [saveRemote], clearing the pending key ONLY after [saveRemote] succeeds.
  Future<({AvatarConfig? avatar, bool synced})> flushPendingAvatar({
    required String userId,
    String? email,
    required Future<void> Function(AvatarConfig config) saveRemote,
  }) async {
    final pending = await readPendingAvatar();
    if (pending == null || !pending.matches(userId: userId, email: email)) {
      return (avatar: null, synced: false);
    }
    try {
      await saveRemote(pending.avatarConfig);
      await clearPendingAvatar();
      return (avatar: pending.avatarConfig, synced: true);
    } catch (_) {
      // Keep the pending record intact so the next login/refresh retries.
      return (avatar: pending.avatarConfig, synced: false);
    }
  }
}
