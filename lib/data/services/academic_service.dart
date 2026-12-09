import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../constants/mock_data.dart';
import '../../domain/models/academic_models.dart';
import '../../domain/models/timetable_models.dart';
import '../../utils/app_version.dart';
import 'apk_updater_service.dart';
import 'supabase_client_service.dart';

const String academicAssetsBucket = 'academic-assets';
const String githubLatestReleaseApiUrl =
    'https://api.github.com/repos/awtpx/samay/releases/latest';

AppPatchUpdate? parseGithubReleaseJson(Map<String, dynamic> release) {
  if (release['draft'] == true || release['prerelease'] == true) return null;
  final tagName = (release['tag_name']?.toString() ?? '').trim();
  if (tagName.isEmpty || isPopupVersionLabel(tagName)) return null;

  final assets = release['assets'];
  String? apkUrl;
  if (assets is List) {
    for (final raw in assets.whereType<Map<dynamic, dynamic>>()) {
      final asset = Map<String, dynamic>.from(raw);
      final name = (asset['name']?.toString() ?? '').toLowerCase();
      final candidate =
          (asset['browser_download_url']?.toString() ?? '').trim();
      if (!name.endsWith('.apk')) continue;
      if (!ApkUpdaterService.isTrustedApkUrl(candidate)) continue;
      apkUrl = candidate;
      if (name == 'samay.apk') break;
    }
  }
  if (apkUrl == null || apkUrl.isEmpty) return null;

  final titleRaw = (release['name']?.toString() ?? '').trim();
  final bodyRaw = (release['body']?.toString() ?? '').trim();
  final publishedAt = (release['published_at']?.toString() ?? '').trim();
  return AppPatchUpdate(
    id: 'github:$tagName',
    versionLabel: tagName,
    title: titleRaw.isNotEmpty ? titleRaw : 'Samay $tagName',
    message: bodyRaw.isNotEmpty
        ? bodyRaw
        : 'New Samay Android APK $tagName is available on GitHub.',
    downloadUrl: apkUrl,
    createdAt: publishedAt,
  );
}

List<AppPatchUpdate> mergeAppUpdatesNewestFirst(List<AppPatchUpdate> items) {
  final byVersion = <String, AppPatchUpdate>{};
  for (final item in items) {
    final key = parseVersionParts(item.versionLabel).join('.');
    final existing = byVersion[key];
    if (existing == null ||
        (!ApkUpdaterService.isTrustedApkUrl(existing.downloadUrl) &&
            ApkUpdaterService.isTrustedApkUrl(item.downloadUrl))) {
      byVersion[key] = item;
    }
  }
  final merged = byVersion.values.toList();
  merged.sort((a, b) => compareVersions(b.versionLabel, a.versionLabel));
  return merged;
}

String? sanitizeRemoteHttpUrl(String? rawUrl) {
  final value = (rawUrl ?? '').trim();
  if (value.isEmpty) return null;
  final parsed = Uri.tryParse(value);
  if (parsed == null) return null;
  if (parsed.scheme == 'http' || parsed.scheme == 'https') {
    if (parsed.host.isNotEmpty) return parsed.toString();
  }
  return null;
}

class AcademicService {
  AcademicService({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;
  SupabaseClient get _client => _injectedClient ?? SupabaseClientService.client;

  Future<void> _notifyBrightResponder({
    required String type,
    required String table,
    required Map<String, dynamic> record,
  }) async {
    final payload = {
      'type': type,
      'table': table,
      'schema': 'public',
      'record': record,
    };
    try {
      await _client.functions.invoke('bright-responder', body: payload);
      return;
    } catch (_) {
      // Fallback cleanly to live rapid-action / sync-push-dispatch slug
    }
    for (final fnName in const ['rapid-action', 'sync-push-dispatch']) {
      try {
        await _client.functions.invoke(fnName, body: payload);
        return;
      } catch (_) {}
    }
  }

  Future<ClassRoom?> verifySecretRoomCode(String codeInput) async {
    final cleaned = codeInput.trim().toUpperCase();
    if (cleaned.isEmpty) return null;
    final res = await _client.rpc<dynamic>(
      'verify_room_code',
      params: {'code_input': cleaned},
    );
    if (res is List && res.isNotEmpty) {
      final first = res.first;
      if (first is Map<dynamic, dynamic>) {
        return ClassRoom.fromJson(Map<String, dynamic>.from(first));
      }
    } else if (res is Map<dynamic, dynamic> && res.isNotEmpty) {
      return ClassRoom.fromJson(Map<String, dynamic>.from(res));
    }
    return null;
  }

  Future<String> registerWithRoomCode({
    required String roomCode,
    required String email,
    required String password,
    required String fullName,
    required String rollNumber,
  }) async {
    final res = await _client.rpc<dynamic>(
      'register_with_room_code',
      params: {
        'room_code_input': roomCode.trim().toUpperCase(),
        'email_input': email.trim().toLowerCase(),
        'password_input': password,
        'full_name_input': fullName.trim().toUpperCase(),
        'roll_number_input': rollNumber.trim().toUpperCase(),
      },
    );
    return res?.toString() ?? '';
  }

  Future<UserProfileRecord?> fetchUserProfile(String userId) async {
    dynamic row;
    try {
      row = await _client
          .from('profiles')
          .select(
            '*, class_rooms(room_name, semester_badge, secret_code, university, department, section)',
          )
          .eq('id', userId)
          .maybeSingle();
    } catch (err) {
      if (!isSchemaMissingError(err)) rethrow;
      row = await _client
          .from('profiles')
          .select('*, class_rooms(room_name, semester_badge, secret_code)')
          .eq('id', userId)
          .maybeSingle();
    }
    if (row == null) return null;

    final map = Map<String, dynamic>.from(row as Map);
    final joinedRoom = map['class_rooms'];
    if (joinedRoom is Map<dynamic, dynamic>) {
      map['room_name'] ??= joinedRoom['room_name'];
      map['semester_badge'] ??= joinedRoom['semester_badge'];
      map['room_code'] ??= joinedRoom['secret_code'];
    }
    return UserProfileRecord.fromJson(map);
  }

  Future<void> updateProfileField(
    String userId,
    Map<String, dynamic> patch,
  ) async {
    await _client.from('profiles').update(patch).eq('id', userId);
  }

  Future<List<ClassRoom>> fetchRooms() async {
    final rows = await _client
        .from('class_rooms')
        .select()
        .order('created_at', ascending: true);
    return (rows as List<dynamic>)
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => ClassRoom.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<ClassRoom> createRoom({
    required String roomName,
    required String semesterBadge,
    required String secretCode,
    required String createdBy,
    String university = '',
    String department = '',
    String section = '',
    String classTeacher = '',
  }) async {
    final fullPayload = {
      'room_name': roomName.trim(),
      'semester_badge': semesterBadge.trim(),
      'secret_code': secretCode.trim().toUpperCase(),
      'created_by': createdBy,
      'university': university.trim(),
      'department': department.trim(),
      'section': section.trim().toUpperCase(),
      'class_teacher': classTeacher.trim(),
    };
    try {
      final row = await _client
          .from('class_rooms')
          .insert(fullPayload)
          .select()
          .single();
      return ClassRoom.fromJson(Map<String, dynamic>.from(row));
    } catch (err) {
      if (!isSchemaMissingError(err)) rethrow;
      // Fallback if upgrade_v30 (class_teacher) or upgrade_v29 columns aren't applied yet
      final fallbackNoTeacher = Map<String, dynamic>.from(fullPayload)
        ..remove('class_teacher');
      try {
        final row = await _client
            .from('class_rooms')
            .insert(fallbackNoTeacher)
            .select()
            .single();
        return ClassRoom.fromJson(Map<String, dynamic>.from(row));
      } catch (err2) {
        if (!isSchemaMissingError(err2)) rethrow;
        final legacyFallback = Map<String, dynamic>.from(fallbackNoTeacher)
          ..remove('university')
          ..remove('department')
          ..remove('section');
        final row = await _client
            .from('class_rooms')
            .insert(legacyFallback)
            .select()
            .single();
        return ClassRoom.fromJson(Map<String, dynamic>.from(row));
      }
    }
  }

  Future<ClassRoom> updateRoomCode(
    String roomId,
    String nextSecretCode, [
    String? nextRoomName,
  ]) =>
      updateRoomDetails(
        roomId: roomId,
        secretCode: nextSecretCode,
        roomName: nextRoomName,
      );

  Future<ClassRoom> updateRoomDetails({
    required String roomId,
    required String secretCode,
    String? roomName,
    String? semesterBadge,
    String? university,
    String? department,
    String? section,
    String? classTeacher,
  }) async {
    final patch = <String, dynamic>{
      'secret_code': secretCode.trim().toUpperCase(),
      if (roomName != null && roomName.trim().isNotEmpty)
        'room_name': roomName.trim(),
      if (semesterBadge != null && semesterBadge.trim().isNotEmpty)
        'semester_badge': semesterBadge.trim(),
      if (university != null) 'university': university.trim(),
      if (department != null) 'department': department.trim(),
      if (section != null) 'section': section.trim().toUpperCase(),
      if (classTeacher != null) 'class_teacher': classTeacher.trim(),
    };
    try {
      final row = await _client
          .from('class_rooms')
          .update(patch)
          .eq('id', roomId)
          .select()
          .single();
      return ClassRoom.fromJson(Map<String, dynamic>.from(row));
    } catch (err) {
      if (!isSchemaMissingError(err)) rethrow;
      final fallbackNoTeacher = Map<String, dynamic>.from(patch)
        ..remove('class_teacher');
      try {
        final row = await _client
            .from('class_rooms')
            .update(fallbackNoTeacher)
            .eq('id', roomId)
            .select()
            .single();
        return ClassRoom.fromJson(Map<String, dynamic>.from(row));
      } catch (err2) {
        if (!isSchemaMissingError(err2)) rethrow;
        final legacyFallback = Map<String, dynamic>.from(fallbackNoTeacher)
          ..remove('university')
          ..remove('department')
          ..remove('section');
        final row = await _client
            .from('class_rooms')
            .update(legacyFallback)
            .eq('id', roomId)
            .select()
            .single();
        return ClassRoom.fromJson(Map<String, dynamic>.from(row));
      }
    }
  }

  Future<void> deleteRoom(String roomId) async {
    await _client.from('class_rooms').delete().eq('id', roomId);
  }

  Future<List<RoomParticipant>> fetchRoomParticipants([String? roomId]) async {
    var query = _client
        .from('profiles')
        .select('id, full_name, roll_number, email, role, room_id');
    if (roomId != null && roomId.isNotEmpty) {
      query = query.eq('room_id', roomId);
    }
    final rows = await query.order('full_name', ascending: true);
    return (rows as List<dynamic>)
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => RoomParticipant.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<({List<RoomMember> members, bool unavailable})> fetchRoomMembers([
    String? roomId,
  ]) async {
    try {
      final res = await _client.rpc<dynamic>(
        'get_room_members',
        params: {'target_room_id': roomId},
      );
      final list = (res as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => RoomMember.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return (members: list, unavailable: false);
    } catch (err) {
      if (isSchemaMissingError(err)) {
        return (members: const <RoomMember>[], unavailable: true);
      }
      rethrow;
    }
  }

  Future<Map<String, String>> fetchRoomPresence([String? roomId]) async {
    try {
      var query = _client
          .from('member_presence')
          .select('user_id, last_seen_at');
      if (roomId != null && roomId.isNotEmpty) {
        query = query.eq('room_id', roomId);
      }
      final rows = await query;
      final map = <String, String>{};
      for (final r in (rows as List<dynamic>).whereType<Map<dynamic, dynamic>>()) {
        final uid = r['user_id']?.toString();
        final ts = r['last_seen_at']?.toString();
        if (uid != null && ts != null) {
          map[uid] = ts;
        }
      }
      return map;
    } catch (_) {
      return const {};
    }
  }

  Future<void> touchMemberPresence([String? roomId]) async {
    try {
      await _client.rpc<dynamic>(
        'touch_member_presence',
        params: {'target_room_id': roomId},
      );
    } catch (_) {}
  }

  Future<void> updateParticipantRole(String participantId, UserRole role) async {
    await _client
        .from('profiles')
        .update({'role': role.wireValue})
        .eq('id', participantId);
  }

  Future<void> assignParticipantRoom(
    String participantId,
    String roomId,
  ) async {
    final room = await _client
        .from('class_rooms')
        .select('id, secret_code, semester_badge')
        .eq('id', roomId)
        .maybeSingle();
    await _client
        .from('profiles')
        .update({
          'room_id': roomId,
          if (room != null) 'room_code': room['secret_code'],
          if (room != null) 'semester_badge': room['semester_badge'],
        })
        .eq('id', participantId);
  }

  Future<void> adminUpdateUserDetails({
    required String targetUid,
    required String fullName,
    required String rollNumber,
    required String email,
    String? password,
    String? roomId,
    UserRole? role,
  }) async {
    await _client.rpc<dynamic>(
      'admin_update_user_details',
      params: {
        'target_uid': targetUid,
        'new_full_name': fullName.trim().toUpperCase(),
        'new_roll_number': rollNumber.trim().toUpperCase(),
        'new_email': email.trim().toLowerCase(),
        'new_password': (password != null && password.trim().isNotEmpty)
            ? password
            : null,
        'new_room_id': roomId,
        'new_role': role?.wireValue,
      },
    );
  }

  Future<void> deleteUserAccount(String targetUid) async {
    try {
      await _client.rpc<dynamic>(
        'admin_delete_user',
        params: {'target_uid': targetUid},
      );
    } catch (err) {
      if (isSchemaMissingError(err)) {
        await _client.from('profiles').delete().eq('id', targetUid);
      } else {
        rethrow;
      }
    }
  }

  Future<List<CourseInfo>> fetchSubjects([String? roomId]) async {
    var query = _client.from('room_subjects').select();
    if (roomId != null && roomId.isNotEmpty) {
      query = query.or('room_id.eq.$roomId,room_id.is.null');
    }
    final rows = await query.order('course_code', ascending: true);
    return (rows as List<dynamic>)
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => CourseInfo.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<CourseInfo> createSubject({
    required String subject,
    required String code,
    required String shortLabel,
    required String instructor,
    required String createdBy,
    String? roomId,
  }) async {
    final row = await _client
        .from('room_subjects')
        .insert({
          'room_id': roomId,
          'subject': subject.trim(),
          'course_code': code.trim().toUpperCase(),
          'short_label': shortLabel.trim(),
          'instructor': instructor.trim(),
          'created_by': createdBy,
        })
        .select()
        .single();
    final map = Map<String, dynamic>.from(row);
    await _notifyBrightResponder(
      type: 'INSERT',
      table: 'room_subjects',
      record: map,
    );
    return CourseInfo.fromJson(map);
  }

  Future<CourseInfo> updateSubject(
    String id, {
    required String subject,
    required String code,
    required String shortLabel,
    required String instructor,
  }) async {
    final row = await _client
        .from('room_subjects')
        .update({
          'subject': subject.trim(),
          'course_code': code.trim().toUpperCase(),
          'short_label': shortLabel.trim(),
          'instructor': instructor.trim(),
        })
        .eq('id', id)
        .select()
        .single();
    final map = Map<String, dynamic>.from(row);
    await _notifyBrightResponder(
      type: 'UPDATE',
      table: 'room_subjects',
      record: map,
    );
    return CourseInfo.fromJson(map);
  }

  Future<void> deleteSubject(String id) async {
    await _client.from('room_subjects').delete().eq('id', id);
  }

  Future<List<DeadlineItem>> fetchDeadlinesForUser(
    String userId, {
    String? roomId,
    UserRole role = UserRole.student,
  }) async {
    final cutoff = DateTime.now()
        .subtract(const Duration(hours: 24))
        .toUtc()
        .toIso8601String();
    var query = _client.from('deadlines').select().gte('due_at', cutoff);
    if (role != UserRole.admin && roomId != null && roomId.isNotEmpty) {
      query = query.or('room_id.eq.$roomId,room_id.is.null');
    }
    final deadlineRows = await query.order('due_at', ascending: true);

    final compRows = await _client
        .from('deadline_completions')
        .select('deadline_id')
        .eq('user_id', userId);

    final completedIds = <String>{};
    for (final c in (compRows as List).whereType<Map<dynamic, dynamic>>()) {
      final did = c['deadline_id']?.toString();
      if (did != null) completedIds.add(did);
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return (deadlineRows as List)
        .whereType<Map<dynamic, dynamic>>()
        .map((r) {
          final map = Map<String, dynamic>.from(r);
          final id = map['id']?.toString() ?? '';
          return DeadlineItem.fromJson(
            map,
            completedOverride: completedIds.contains(id),
          );
        })
        .where((d) => d.dueAt > nowMs)
        .toList();
  }

  Future<void> pruneExpiredDeadlines([String? roomId]) async {
    try {
      final cutoff = DateTime.now().toUtc().toIso8601String();
      var query = _client.from('deadlines').delete().lt('due_at', cutoff);
      if (roomId != null && roomId.isNotEmpty) {
        query = query.eq('room_id', roomId);
      }
      await query;
    } catch (_) {}
  }

  Future<void> toggleDeadlineCompletion({
    required String deadlineId,
    required String userId,
    required bool completed,
  }) async {
    if (completed) {
      await _client.from('deadline_completions').upsert({
        'deadline_id': deadlineId,
        'user_id': userId,
        'completed_at': DateTime.now().toUtc().toIso8601String(),
      });
    } else {
      await _client
          .from('deadline_completions')
          .delete()
          .eq('deadline_id', deadlineId)
          .eq('user_id', userId);
    }
  }

  Future<DeadlineItem> createDeadline({
    required NewDeadlineInput input,
    required String createdBy,
    required UploaderRole postedBy,
    required String courseCode,
  }) async {
    final dueMs =
        input.dueAt ??
        DateTime.now().millisecondsSinceEpoch +
            ((input.hoursFromNow ?? 24) * 3600000).round();
    final row = await _client
        .from('deadlines')
        .insert({
          'room_id': input.roomId,
          'title': input.title.trim(),
          'subject': input.subject.trim(),
          'course_code': courseCode,
          'task_type': input.type.wireValue,
          'due_at': DateTime.fromMillisecondsSinceEpoch(
            dueMs,
          ).toUtc().toIso8601String(),
          'posted_by': postedBy.wireValue,
          'description': input.description.trim(),
          'submission_mode': input.submissionMode.trim().isNotEmpty
              ? input.submissionMode.trim()
              : 'LMS Portal Upload',
          'created_by': createdBy,
        })
        .select()
        .single();
    final map = Map<String, dynamic>.from(row);
    await _notifyBrightResponder(
      type: 'INSERT',
      table: 'deadlines',
      record: map,
    );
    return DeadlineItem.fromJson(map);
  }

  Future<DeadlineItem> updateDeadline(
    String id, {
    required NewDeadlineInput input,
    required String courseCode,
  }) async {
    final dueMs =
        input.dueAt ??
        DateTime.now().millisecondsSinceEpoch +
            ((input.hoursFromNow ?? 24) * 3600000).round();
    final row = await _client
        .from('deadlines')
        .update({
          'room_id': input.roomId,
          'title': input.title.trim(),
          'subject': input.subject.trim(),
          'course_code': courseCode,
          'task_type': input.type.wireValue,
          'due_at': DateTime.fromMillisecondsSinceEpoch(
            dueMs,
          ).toUtc().toIso8601String(),
          'description': input.description.trim(),
          'submission_mode': input.submissionMode.trim(),
        })
        .eq('id', id)
        .select()
        .single();
    final map = Map<String, dynamic>.from(row);
    await _notifyBrightResponder(
      type: 'UPDATE',
      table: 'deadlines',
      record: map,
    );
    return DeadlineItem.fromJson(map);
  }

  Future<void> deleteDeadline(String id) async {
    await _client.from('deadlines').delete().eq('id', id);
  }

  Future<List<AssetItem>> fetchAssets({
    String? roomId,
    UserRole role = UserRole.student,
    Set<String> cachedAssetIds = const {},
  }) async {
    var query = _client.from('assets').select();
    if (role != UserRole.admin && roomId != null && roomId.isNotEmpty) {
      query = query.or('room_id.eq.$roomId,room_id.is.null');
    }
    final rows = await query.order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .whereType<Map<dynamic, dynamic>>()
        .map((r) {
          final map = Map<String, dynamic>.from(r);
          final id = map['id']?.toString() ?? '';
          return AssetItem.fromJson(
            map,
            offlineCachedOverride: cachedAssetIds.contains(id),
          );
        })
        .toList();
  }

  Future<({String storagePath, String fileUrl})> uploadStorageBytes({
    required String courseCode,
    required String fileName,
    required Uint8List bytes,
    String? contentType,
  }) async {
    final safeCode = courseCode
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9_-]'), '_');
    final safeName = fileName
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final ts = DateTime.now().millisecondsSinceEpoch;
    final nonce = math.Random().nextInt(9999).toString().padLeft(4, '0');
    final path = '$safeCode/$ts-$nonce-$safeName';

    await _client.storage
        .from(academicAssetsBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType ?? 'application/octet-stream',
            upsert: false,
          ),
        );
    final publicUrl = _client.storage
        .from(academicAssetsBucket)
        .getPublicUrl(path);
    return (storagePath: path, fileUrl: publicUrl);
  }

  Future<void> removeStorageObject(String storagePath) async {
    if (storagePath.trim().isEmpty) return;
    try {
      await _client.storage.from(academicAssetsBucket).remove([storagePath]);
    } catch (_) {}
  }

  Future<AssetItem> createAsset({
    required NewAssetInput input,
    required String createdBy,
    required UploaderRole uploaderRole,
    required String uploaderName,
    required String courseCode,
    String? storagePath,
    String? fileUrl,
  }) async {
    final sizeMb =
        double.tryParse(
          input.sizeLabel.replaceAll(RegExp(r'[^0-9.]'), ''),
        ) ??
        1.0;
    final previewPages = buildDefaultPreviewPages(
      title: input.title,
      subject: input.subject,
      courseCode: courseCode,
      summary: input.summary,
      fileName: input.pickedFile?.name,
    );

    final payload = <String, dynamic>{
      'room_id': input.roomId,
      'title': input.title.trim(),
      'subject': input.subject.trim(),
      'course_code': courseCode,
      'category': input.category.wireValue,
      'file_type': input.fileType.wireValue,
      'uploader_role': uploaderRole.wireValue,
      'uploader_name': uploaderName,
      'size_label': input.sizeLabel.trim().isNotEmpty
          ? input.sizeLabel.trim()
          : '${sizeMb.toStringAsFixed(1)} MB',
      'size_mb': sizeMb,
      if (storagePath != null) 'storage_path': storagePath,
      if (fileUrl != null) 'file_url': fileUrl,
      'summary': input.summary.trim(),
      'page_count': previewPages.length,
      'preview_pages': previewPages.map((e) => e.toJson()).toList(),
      'created_by': createdBy,
    };

    Map<String, dynamic> row;
    try {
      row = Map<String, dynamic>.from(
        await _client.from('assets').insert(payload).select().single(),
      );
    } on PostgrestException catch (e) {
      if (e.code == '23514') {
        payload['file_type'] =
            input.fileType == AssetFileType.ppt ? 'PDF' : 'DOCX';
        row = Map<String, dynamic>.from(
          await _client.from('assets').insert(payload).select().single(),
        );
      } else {
        rethrow;
      }
    }

    await _notifyBrightResponder(
      type: 'INSERT',
      table: 'assets',
      record: row,
    );
    return AssetItem.fromJson(row);
  }

  Future<AssetItem> updateAsset(
    String id, {
    required NewAssetInput input,
    required String courseCode,
    String? storagePath,
    String? fileUrl,
  }) async {
    final sizeMb =
        double.tryParse(
          input.sizeLabel.replaceAll(RegExp(r'[^0-9.]'), ''),
        ) ??
        1.0;
    final patch = <String, dynamic>{
      'room_id': input.roomId,
      'title': input.title.trim(),
      'subject': input.subject.trim(),
      'course_code': courseCode,
      'category': input.category.wireValue,
      'file_type': input.fileType.wireValue,
      'size_label': input.sizeLabel.trim().isNotEmpty
          ? input.sizeLabel.trim()
          : '${sizeMb.toStringAsFixed(1)} MB',
      'size_mb': sizeMb,
      'summary': input.summary.trim(),
      if (storagePath != null) 'storage_path': storagePath,
      if (fileUrl != null) 'file_url': fileUrl,
    };
    final row = Map<String, dynamic>.from(
      await _client.from('assets').update(patch).eq('id', id).select().single(),
    );
    return AssetItem.fromJson(row);
  }

  Future<void> deleteAsset(String id, {String? storagePath}) async {
    await _client.from('assets').delete().eq('id', id);
    if (storagePath != null && storagePath.isNotEmpty) {
      await removeStorageObject(storagePath);
    }
  }

  Future<AppPatchUpdate?> fetchLatestGithubRelease() async {
    try {
      final resp = await http
          .get(
            Uri.parse(githubLatestReleaseApiUrl),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Samay-Updater',
            },
          )
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return null;
      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic>) return null;
      return parseGithubReleaseJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<AppPatchUpdate?> fetchLatestAppUpdate() async {
    final updates = await fetchAppUpdates();
    return updates.isNotEmpty ? updates.first : null;
  }

  Future<List<AppPatchUpdate>> fetchAppUpdates() async {
    final List<AppPatchUpdate> supabaseUpdates = <AppPatchUpdate>[];
    final Future<AppPatchUpdate?> ghFuture = fetchLatestGithubRelease();

    try {
      final rows = await _client
          .from('app_updates')
          .select()
          .order('created_at', ascending: false)
          .limit(30);
      supabaseUpdates.addAll(
        (rows as List<dynamic>)
            .whereType<Map<dynamic, dynamic>>()
            .map((r) => AppPatchUpdate.fromJson(Map<String, dynamic>.from(r)))
            .where((u) => !u.versionLabel.toUpperCase().startsWith('POPUP:')),
      );
    } catch (_) {}

    final ghRelease = await ghFuture;
    if (ghRelease != null) {
      supabaseUpdates.add(ghRelease);
    }
    return mergeAppUpdatesNewestFirst(supabaseUpdates);
  }

  Future<AppPatchUpdate> publishAppUpdate({
    required String versionLabel,
    required String title,
    required String message,
    required String downloadUrl,
    required String createdBy,
  }) async {
    final row = Map<String, dynamic>.from(
      await _client
          .from('app_updates')
          .insert({
            'version_label': versionLabel.trim(),
            'title': title.trim(),
            'message': message.trim(),
            'download_url': downloadUrl.trim(),
            'created_by': createdBy,
          })
          .select()
          .single(),
    );
    await _notifyBrightResponder(
      type: 'INSERT',
      table: 'app_updates',
      record: row,
    );
    return AppPatchUpdate.fromJson(row);
  }

  Future<void> deleteAppUpdate(String id) async {
    await _client.from('app_updates').delete().eq('id', id);
  }

  AdminPopupMessage? parseFallbackPopupRow(Map<String, dynamic> row) {
    final v = row['version_label']?.toString() ?? '';
    if (!v.toUpperCase().startsWith('POPUP:')) return null;
    final parts = v.split(':');
    final sev = parts.length > 1
        ? AdminPopupSeverity.fromWire(parts[1])
        : AdminPopupSeverity.info;
    String? targetRoomId;
    String? targetUserId;
    if (parts.length > 3) {
      if (parts[2].toUpperCase() == 'ROOM') targetRoomId = parts[3];
      if (parts[2].toUpperCase() == 'USER') targetUserId = parts[3];
    }

    String? actionUrl;
    String? actionLabel;
    String? imageUrl;
    String? imageStoragePath;
    final rawDl = row['download_url']?.toString() ?? '';
    if (rawDl.startsWith('{')) {
      try {
        final decoded = jsonDecode(rawDl) as Map<String, dynamic>;
        actionUrl = sanitizeRemoteHttpUrl(decoded['u']?.toString());
        actionLabel = decoded['l']?.toString();
        imageUrl = sanitizeRemoteHttpUrl(decoded['img']?.toString());
        imageStoragePath = decoded['sp']?.toString();
      } catch (_) {}
    } else if (!rawDl.startsWith('none://')) {
      actionUrl = sanitizeRemoteHttpUrl(rawDl);
    }

    return AdminPopupMessage(
      id: row['id']?.toString() ?? '',
      title: row['title']?.toString() ?? '',
      message: row['message']?.toString() ?? '',
      severity: sev,
      targetRoomId: targetRoomId,
      targetUserId: targetUserId,
      actionLabel: actionLabel,
      actionUrl: actionUrl,
      imageUrl: imageUrl,
      imageStoragePath: imageStoragePath,
      createdAt: row['created_at']?.toString() ?? '',
      source: 'updates_fallback',
    );
  }

  Future<List<AdminPopupMessage>> fetchAdminPopups() async {
    try {
      final rows = await _client
          .from('app_popups')
          .select()
          .order('created_at', ascending: false)
          .limit(30);
      return (rows as List<dynamic>)
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => AdminPopupMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (err) {
      if (!isSchemaMissingError(err)) return const [];
      try {
        final rows = await _client
            .from('app_updates')
            .select()
            .order('created_at', ascending: false)
            .limit(40);
        return (rows as List<dynamic>)
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => parseFallbackPopupRow(Map<String, dynamic>.from(e)))
            .whereType<AdminPopupMessage>()
            .toList();
      } catch (_) {
        return const [];
      }
    }
  }

  Future<AdminPopupMessage> createAdminPopup({
    required String title,
    required String message,
    required AdminPopupSeverity severity,
    required String createdBy,
    String? targetRoomId,
    String? targetUserId,
    String? actionLabel,
    String? actionUrl,
    String? imageUrl,
    String? imageStoragePath,
  }) async {
    final cleanActionUrl = sanitizeRemoteHttpUrl(actionUrl);
    final cleanImageUrl = sanitizeRemoteHttpUrl(imageUrl);
    try {
      final row = Map<String, dynamic>.from(
        await _client
            .from('app_popups')
            .insert({
              'title': title.trim(),
              'message': message.trim(),
              'severity': severity.wireValue,
              if (targetRoomId != null && targetRoomId.isNotEmpty)
                'target_room_id': targetRoomId,
              if (targetUserId != null && targetUserId.isNotEmpty)
                'target_user_id': targetUserId,
              if (actionLabel != null && actionLabel.trim().isNotEmpty)
                'action_label': actionLabel.trim(),
              if (cleanActionUrl != null) 'action_url': cleanActionUrl,
              if (cleanImageUrl != null) 'image_url': cleanImageUrl,
              if (imageStoragePath != null && imageStoragePath.isNotEmpty)
                'image_storage_path': imageStoragePath,
              'created_by': createdBy,
            })
            .select()
            .single(),
      );
      await _notifyBrightResponder(
        type: 'INSERT',
        table: 'app_popups',
        record: row,
      );
      return AdminPopupMessage.fromJson(row);
    } catch (err) {
      if (!isSchemaMissingError(err)) rethrow;
      final scopeTag = (targetUserId != null && targetUserId.isNotEmpty)
          ? 'USER:$targetUserId'
          : (targetRoomId != null && targetRoomId.isNotEmpty)
          ? 'ROOM:$targetRoomId'
          : 'ALL:';
      final packed = jsonEncode({
        if (cleanActionUrl != null) 'u': cleanActionUrl,
        if (actionLabel != null && actionLabel.trim().isNotEmpty)
          'l': actionLabel.trim(),
        if (cleanImageUrl != null) 'img': cleanImageUrl,
        if (imageStoragePath != null && imageStoragePath.isNotEmpty)
          'sp': imageStoragePath,
      });
      final row = Map<String, dynamic>.from(
        await _client
            .from('app_updates')
            .insert({
              'version_label': 'POPUP:${severity.wireValue}:$scopeTag',
              'title': title.trim(),
              'message': message.trim(),
              'download_url': packed == '{}' ? 'none://popup' : packed,
              'created_by': createdBy,
            })
            .select()
            .single(),
      );
      await _notifyBrightResponder(
        type: 'INSERT',
        table: 'app_updates',
        record: row,
      );
      return parseFallbackPopupRow(row) ??
          AdminPopupMessage(
            id: row['id']?.toString() ?? '',
            title: title.trim(),
            message: message.trim(),
            severity: severity,
            targetRoomId: targetRoomId,
            targetUserId: targetUserId,
            actionLabel: actionLabel,
            actionUrl: cleanActionUrl,
            imageUrl: cleanImageUrl,
            imageStoragePath: imageStoragePath,
            createdAt: row['created_at']?.toString() ?? '',
            source: 'updates_fallback',
          );
    }
  }

  Future<void> deleteAdminPopup(
    String popupId, {
    String source = 'popups',
    String? imageStoragePath,
  }) async {
    final table = source == 'updates_fallback' ? 'app_updates' : 'app_popups';
    await _client.from(table).delete().eq('id', popupId);
    if (imageStoragePath != null && imageStoragePath.isNotEmpty) {
      await removeStorageObject(imageStoragePath);
    }
  }

  Future<void> upsertDevicePushToken({
    required String userId,
    String? roomId,
    required String devicePushToken,
    String? expoPushToken,
    required String platform,
    required String appVersion,
  }) async {
    await _client.from('device_push_tokens').upsert({
      'user_id': userId,
      'room_id': roomId,
      if (expoPushToken != null) 'expo_push_token': expoPushToken,
      'device_push_token': devicePushToken,
      'platform': platform,
      'app_version': appVersion,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,platform,device_push_token');
  }

  Future<({List<RoomMessage> messages, bool schemaReady})> fetchRoomMessages(
    String roomId,
  ) async {
    try {
      final rows = await _client
          .from('room_messages')
          .select()
          .eq('room_id', roomId)
          .order('created_at', ascending: true)
          .limit(200);
      final msgs = (rows as List<dynamic>)
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => RoomMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return (messages: msgs, schemaReady: true);
    } catch (err) {
      if (isSchemaMissingError(err)) {
        return (messages: const <RoomMessage>[], schemaReady: false);
      }
      rethrow;
    }
  }

  Future<RoomMessage> sendRoomMessage({
    required String roomId,
    required String senderId,
    required String senderName,
    required UserRole senderRole,
    required String body,
  }) async {
    final trimmed = body.trim();
    final safeBody = trimmed.length > 2000
        ? trimmed.substring(0, 2000)
        : trimmed;
    final row = await _client
        .from('room_messages')
        .insert({
          'room_id': roomId,
          'sender_id': senderId,
          'sender_name': senderName,
          'sender_role': senderRole.wireValue,
          'body': safeBody,
        })
        .select()
        .single();
    final map = Map<String, dynamic>.from(row);
    unawaited(
      _notifyBrightResponder(
        type: 'INSERT',
        table: 'room_messages',
        record: map,
      ),
    );
    return RoomMessage.fromJson(map);
  }

  Future<void> deleteRoomMessage(String messageId) async {
    await _client.from('room_messages').delete().eq('id', messageId);
  }

  Future<void> resetRoomMessages(String roomId) async {
    await _client.from('room_messages').delete().eq('room_id', roomId);
  }

  Future<({List<DmConversation> conversations, bool schemaReady})>
  fetchDmConversations() async {
    try {
      final rows = await _client
          .from('dm_conversations')
          .select()
          .order('last_message_at', ascending: false)
          .limit(100);
      final list = (rows as List<dynamic>)
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => DmConversation.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return (conversations: list, schemaReady: true);
    } catch (err) {
      if (isSchemaMissingError(err)) {
        return (conversations: const <DmConversation>[], schemaReady: false);
      }
      rethrow;
    }
  }

  Future<DmConversation> getOrCreateDmConversation(String peerId) async {
    final res = await _client.rpc<dynamic>(
      'get_or_create_dm_conversation',
      params: {'peer_id': peerId},
    );
    if (res is Map<dynamic, dynamic>) {
      return DmConversation.fromJson(Map<String, dynamic>.from(res));
    }
    if (res is List && res.isNotEmpty && res.first is Map<dynamic, dynamic>) {
      return DmConversation.fromJson(
        Map<String, dynamic>.from(res.first as Map<dynamic, dynamic>),
      );
    }
    throw Exception('Could not start direct chat conversation.');
  }

  Future<({List<DmMessage> messages, bool schemaReady})> fetchDmMessages(
    String conversationId, {
    int limit = 120,
  }) async {
    try {
      final rows = await _client
          .from('dm_messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: false)
          .limit(limit);
      final msgs = (rows as List<dynamic>)
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => DmMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList()
          .reversed
          .toList();
      return (messages: msgs, schemaReady: true);
    } catch (err) {
      if (isSchemaMissingError(err)) {
        return (messages: const <DmMessage>[], schemaReady: false);
      }
      rethrow;
    }
  }

  Future<DmMessage> sendDmMessage({
    required String conversationId,
    required String senderId,
    required String body,
    String? replyToId,
    String? replyPreview,
  }) async {
    final trimmed = body.trim();
    final safeBody = trimmed.length > 2000
        ? trimmed.substring(0, 2000)
        : trimmed;
    final cleanReply = (replyPreview ?? '').trim();
    final safeReply = cleanReply.length > 140
        ? cleanReply.substring(0, 140)
        : cleanReply;

    final row = await _client
        .from('dm_messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': senderId,
          'body': safeBody,
          if (replyToId != null && replyToId.isNotEmpty)
            'reply_to_id': replyToId,
          if (safeReply.isNotEmpty) 'reply_preview': safeReply,
        })
        .select()
        .single();
    final map = Map<String, dynamic>.from(row);
    unawaited(
      _notifyBrightResponder(
        type: 'INSERT',
        table: 'dm_messages',
        record: map,
      ),
    );
    return DmMessage.fromJson(map);
  }

  Future<void> softDeleteDmMessage(String messageId) async {
    await _client
        .from('dm_messages')
        .update({'is_deleted': true, 'body': 'Message deleted'})
        .eq('id', messageId);
  }

  Future<String?> markDmConversationRead(String conversationId) async {
    final res = await _client.rpc<dynamic>(
      'mark_dm_conversation_read',
      params: {'conv_id': conversationId},
    );
    return res?.toString();
  }

  Future<({RoomTimetableMeta? meta, List<TimetableSlot> slots, bool schemaReady})>
  fetchRoomTimetable(String? roomId) async {
    if (roomId == null || roomId.trim().isEmpty) {
      return (meta: null, slots: const <TimetableSlot>[], schemaReady: true);
    }
    try {
      final metaRow = await _client
          .from('room_timetables')
          .select()
          .eq('room_id', roomId)
          .maybeSingle();
      final slotRows = await _client
          .from('room_timetable_slots')
          .select()
          .eq('room_id', roomId)
          .order('day_of_week', ascending: true)
          .order('start_period', ascending: true);

      final meta = metaRow != null
          ? RoomTimetableMeta.fromJson(Map<String, dynamic>.from(metaRow))
          : null;
      final slots = (slotRows as List<dynamic>)
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => TimetableSlot.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return (meta: meta, slots: slots, schemaReady: true);
    } catch (err) {
      if (isSchemaMissingError(err)) {
        return (meta: null, slots: const <TimetableSlot>[], schemaReady: false);
      }
      rethrow;
    }
  }

  Future<RoomTimetableMeta> upsertRoomTimetableMeta(
    RoomTimetableMeta meta, {
    String? updatedBy,
  }) async {
    final payload = meta.toJson()
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
    if (updatedBy != null && updatedBy.isNotEmpty) {
      payload['updated_by'] = updatedBy;
    }
    try {
      final row = await _client
          .from('room_timetables')
          .upsert(payload, onConflict: 'room_id')
          .select()
          .single();
      return RoomTimetableMeta.fromJson(Map<String, dynamic>.from(row));
    } catch (err) {
      if (!isSchemaMissingError(err)) rethrow;
      final fallback = Map<String, dynamic>.from(payload)..remove('working_days');
      final row = await _client
          .from('room_timetables')
          .upsert(fallback, onConflict: 'room_id')
          .select()
          .single();
      return RoomTimetableMeta.fromJson(Map<String, dynamic>.from(row));
    }
  }

  Future<TimetableSlot> upsertTimetableSlot(TimetableSlot slot) async {
    final isNew = slot.id.isEmpty || slot.id.startsWith('seed-');
    final payload = slot.toJson(includeId: !isNew)
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final row = isNew
        ? await _client
            .from('room_timetable_slots')
            .insert(payload)
            .select()
            .single()
        : await _client
            .from('room_timetable_slots')
            .upsert(payload)
            .select()
            .single();
    return TimetableSlot.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> deleteTimetableSlot(String slotId) async {
    await _client.from('room_timetable_slots').delete().eq('id', slotId);
  }

  Future<({RoomTimetableMeta meta, List<TimetableSlot> slots})>
  bulkReplaceTimetable({
    required RoomTimetableMeta meta,
    required List<TimetableSlot> slots,
    String? updatedBy,
  }) async {
    final savedMeta = await upsertRoomTimetableMeta(meta, updatedBy: updatedBy);
    await _client.from('room_timetable_slots').delete().eq('room_id', meta.roomId);
    if (slots.isEmpty) {
      return (meta: savedMeta, slots: const <TimetableSlot>[]);
    }
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final inserts = slots
        .map(
          (s) => s.copyWith(roomId: meta.roomId).toJson(includeId: false)
            ..['updated_at'] = nowIso,
        )
        .toList();
    final inserted = await _client
        .from('room_timetable_slots')
        .insert(inserts)
        .select();
    final savedSlots = (inserted as List<dynamic>)
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => TimetableSlot.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return (meta: savedMeta, slots: savedSlots);
  }

  Future<int> syncRoomSubjectsFromTimetable({
    required String roomId,
    required List<TimetableSlot> slots,
  }) async {
    final summary = TimetableScheduleHelper.summarizeCourses(slots);
    final rows = summary
        .where(
          (c) =>
              c.slotKind != TimetableSlotKind.activity &&
              c.slotKind != TimetableSlotKind.free &&
              c.courseCode.trim().isNotEmpty,
        )
        .map(
          (c) => {
            'room_id': roomId,
            'course_code': c.courseCode.trim().toUpperCase(),
            'subject': c.courseName.trim(),
            'short_label': c.courseCode.trim().toUpperCase(),
            'instructor': c.faculties.isNotEmpty
                ? c.faculties.join(' & ')
                : 'Faculty',
          },
        )
        .toList();
    if (rows.isEmpty) return 0;
    await _client.from('room_subjects').upsert(
          rows,
          onConflict: 'room_id,upper(course_code)',
          ignoreDuplicates: true,
        );
    return rows.length;
  }
}
