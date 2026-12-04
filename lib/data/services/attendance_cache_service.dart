import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/attendance_models.dart';
import '../../utils/attendance_logic.dart';
import 'device_reliability_service.dart';

class AttendanceCacheService {
  AttendanceCacheService({required DeviceReliabilityService reliability})
    : _reliability = reliability;

  final DeviceReliabilityService _reliability;

  static const String _snapshotPrefix = 'academics-hub:attendance-snapshot:v2:';
  static const String _targetPrefix = 'academics-hub:attendance-target:v2:';
  static const String _credsPrefix = 'academics-hub:cue-creds:v2:';
  static const String _encryptedPrefix = 'enc:';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<AttendanceSnapshot?> readAttendanceSnapshot(String userId) async {
    if (userId.trim().isEmpty) return null;
    try {
      final prefs = await _prefs;
      final raw = prefs.getString('$_snapshotPrefix$userId');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return AttendanceSnapshot.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> writeAttendanceSnapshot(
    String userId,
    AttendanceSnapshot snapshot,
  ) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await _prefs;
      await prefs.setString(
        '$_snapshotPrefix$userId',
        jsonEncode(snapshot.toJson()),
      );
    } catch (_) {}
  }

  Future<void> clearAttendanceSnapshot(String userId) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await _prefs;
      await prefs.remove('$_snapshotPrefix$userId');
    } catch (_) {}
  }

  Future<int> readAttendanceTarget(String userId) async {
    if (userId.trim().isEmpty) return defaultAttendanceTarget;
    try {
      final prefs = await _prefs;
      final val = prefs.getInt('$_targetPrefix$userId');
      if (val == null) return defaultAttendanceTarget;
      return val.clamp(50, 99);
    } catch (_) {
      return defaultAttendanceTarget;
    }
  }

  Future<void> writeAttendanceTarget(String userId, int target) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await _prefs;
      await prefs.setInt('$_targetPrefix$userId', target.clamp(50, 99));
    } catch (_) {}
  }

  Future<CueCredentials?> readCueCredentials(String userId) async {
    if (userId.trim().isEmpty) return null;
    try {
      final prefs = await _prefs;
      final raw = prefs.getString('$_credsPrefix$userId');
      if (raw == null || raw.isEmpty) return null;

      var jsonStr = raw;
      if (raw.startsWith(_encryptedPrefix)) {
        final decrypted = await _reliability.decryptSecret(
          raw.substring(_encryptedPrefix.length),
        );
        if (decrypted == null || decrypted.isEmpty) {
          await prefs.remove('$_credsPrefix$userId');
          return null;
        }
        jsonStr = decrypted;
      }

      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map<String, dynamic>) return null;
      final creds = CueCredentials.fromJson(decoded);
      if (!kIsWeb && !raw.startsWith(_encryptedPrefix)) {
        await writeCueCredentials(userId, creds);
      }
      return creds;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeCueCredentials(String userId, CueCredentials creds) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await _prefs;
      final jsonStr = jsonEncode(creds.toJson());
      if (!kIsWeb) {
        final encrypted = await _reliability.encryptSecret(jsonStr);
        if (encrypted != null && encrypted.isNotEmpty) {
          await prefs.setString(
            '$_credsPrefix$userId',
            '$_encryptedPrefix$encrypted',
          );
          return;
        }
      }
      await prefs.setString('$_credsPrefix$userId', jsonStr);
    } catch (_) {}
  }

  Future<void> clearCueCredentials(String userId) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await _prefs;
      await prefs.remove('$_credsPrefix$userId');
    } catch (_) {}
  }
}
