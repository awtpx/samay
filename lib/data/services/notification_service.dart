import 'dart:convert';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/models/academic_models.dart';
import 'device_reliability_service.dart';

class NotificationSoundOption {
  const NotificationSoundOption({
    required this.id,
    required this.label,
    required this.subtitle,
  });

  final String id;
  final String label;
  final String subtitle;
}

const List<NotificationSoundOption> notificationSoundOptions = [
  NotificationSoundOption(
    id: 'samay_chime',
    label: 'Samay Chime',
    subtitle: 'Crisp warm dual-tone alert',
  ),
  NotificationSoundOption(
    id: 'samay_bell',
    label: 'Bell',
    subtitle: 'Clear academic bell chime',
  ),
  NotificationSoundOption(
    id: 'samay_pulse',
    label: 'Pulse',
    subtitle: 'Modern rhythmic ping',
  ),
  NotificationSoundOption(
    id: 'samay_soft',
    label: 'Soft Tone',
    subtitle: 'Gentle low-distraction tone',
  ),
  NotificationSoundOption(
    id: 'default',
    label: 'Phone Default',
    subtitle: 'System notification sound',
  ),
  NotificationSoundOption(
    id: 'silent',
    label: 'Silent',
    subtitle: 'Visual banner only',
  ),
];

class NotificationService {
  NotificationService({required DeviceReliabilityService reliability})
    : _reliability = reliability;

  final DeviceReliabilityService _reliability;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _initialized = false;
  bool _pluginReady = false;
  static const String _deviceSoundPrefsKey =
      'academics-hub:device-sound-prefs:v1';
  static const String _recentAlertsKey = 'academics-hub:recent-alerts:v1';
  static const int _maxScheduledReminders = 40;
  static const int _dedupWindowMs = 180000;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) {
      _initialized = true;
      return;
    }

    try {
      tz.initializeTimeZones();
      if (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) {
        const androidInit = AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        );
        const settings = InitializationSettings(android: androidInit);
        await _plugin.initialize(settings: settings);
        await _ensureBundledAndroidChannels();
        _pluginReady = true;
      }
    } catch (_) {
      // Safe fallback when running on desktop/headless test bindings without
      // a registered local notifications platform implementation.
      _pluginReady = false;
    }
    _initialized = true;
  }

  Future<void> _ensureBundledAndroidChannels() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidImpl == null) return;

    const channels = [
      (
        id: 'deadline-alerts',
        name: 'Samay Deadline Alerts',
        sound: 'samay_chime',
        silent: false,
      ),
      (
        id: 'deadline-alerts-chime',
        name: 'Samay Chime Alerts',
        sound: 'samay_chime',
        silent: false,
      ),
      (
        id: 'deadline-alerts-bell',
        name: 'Samay Bell Alerts',
        sound: 'samay_bell',
        silent: false,
      ),
      (
        id: 'deadline-alerts-pulse',
        name: 'Samay Pulse Alerts',
        sound: 'samay_pulse',
        silent: false,
      ),
      (
        id: 'deadline-alerts-soft',
        name: 'Samay Soft Alerts',
        sound: 'samay_soft',
        silent: false,
      ),
      (
        id: 'deadline-alerts-silent',
        name: 'Samay Silent Alerts',
        sound: '',
        silent: true,
      ),
    ];

    for (final ch in channels) {
      await androidImpl.createNotificationChannel(
        AndroidNotificationChannel(
          ch.id,
          ch.name,
          importance: ch.silent ? Importance.defaultImportance : Importance.max,
          playSound: !ch.silent,
          sound: (!ch.silent && ch.sound.isNotEmpty)
              ? RawResourceAndroidNotificationSound(ch.sound)
              : null,
          enableVibration: !ch.silent,
        ),
      );
    }
  }

  Future<String> resolveChannelId(ReminderPrefs prefs) async {
    switch (prefs.notificationSound) {
      case 'samay_bell':
        return 'deadline-alerts-bell';
      case 'samay_pulse':
        return 'deadline-alerts-pulse';
      case 'samay_soft':
        return 'deadline-alerts-soft';
      case 'silent':
        return 'deadline-alerts-silent';
      case 'default':
        return 'deadline-alerts';
      case 'custom':
        if (prefs.customSoundUri.isNotEmpty && !kIsWeb) {
          final hash = prefs.customSoundUri.hashCode.abs().toRadixString(36);
          final chId = 'deadline-alerts-custom-$hash';
          final created = await _reliability.ensureCustomSoundChannel(
            chId,
            'Samay Custom Sound',
            prefs.customSoundUri,
          );
          if (created != null && created.isNotEmpty) return created;
        }
        return 'deadline-alerts';
      case 'samay_chime':
      default:
        return 'deadline-alerts-chime';
    }
  }

  Future<void> saveDeviceSoundPrefs(ReminderPrefs prefs) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
        _deviceSoundPrefsKey,
        jsonEncode({
          'notificationSound': prefs.notificationSound,
          'customSoundUri': prefs.customSoundUri,
          'customSoundName': prefs.customSoundName,
        }),
      );
    } catch (_) {}
  }

  Future<ReminderPrefs> mergeWithDeviceSoundPrefs(ReminderPrefs remote) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_deviceSoundPrefsKey);
      if (raw == null || raw.isEmpty) return remote;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return remote.copyWith(
        notificationSound: decoded['notificationSound']?.toString(),
        customSoundUri: decoded['customSoundUri']?.toString(),
        customSoundName: decoded['customSoundName']?.toString(),
      );
    } catch (_) {
      return remote;
    }
  }

  Future<void> previewSound(String soundId, {String? customSoundUri}) async {
    if (soundId == 'silent') return;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final ok = await _reliability.playNotificationSoundPreview(
        soundId,
        customSoundUri: customSoundUri,
      );
      if (ok) return;
    }
    try {
      await _audioPlayer.stop();
      if (soundId == 'custom' &&
          customSoundUri != null &&
          customSoundUri.isNotEmpty) {
        await _audioPlayer.play(DeviceFileSource(customSoundUri));
        return;
      }
      final file = soundId == 'default' ? 'samay_chime' : soundId;
      await _audioPlayer.play(AssetSource('sounds/$file.wav'));
    } catch (_) {}
  }

  bool isWithinQuietHours(ReminderPrefs prefs, [DateTime? at]) {
    if (!prefs.quietHoursEnabled) return false;
    final dt = at ?? DateTime.now();
    final nowMins = dt.hour * 60 + dt.minute;
    final startMins = _parseMinutes(prefs.quietHoursStart, 23 * 60);
    final endMins = _parseMinutes(prefs.quietHoursEnd, 7 * 60);
    if (startMins == endMins) return false;
    if (startMins < endMins) {
      return nowMins >= startMins && nowMins < endMins;
    }
    return nowMins >= startMins || nowMins < endMins;
  }

  int _parseMinutes(String hhmm, int fallback) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return fallback;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return h * 60 + m;
  }

  Future<bool> _isDuplicateAlert(String dedupKey) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_recentAlertsKey);
      final map = raw != null && raw.isNotEmpty
          ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
          : <String, dynamic>{};
      final now = DateTime.now().millisecondsSinceEpoch;
      map.removeWhere(
        (_, v) => v is! num || (now - v.toInt()) > _dedupWindowMs,
      );
      final prev = map[dedupKey];
      if (prev is num && (now - prev.toInt()) < _dedupWindowMs) {
        return true;
      }
      map[dedupKey] = now;
      await sp.setString(_recentAlertsKey, jsonEncode(map));
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> sendImmediatePhoneAlert({
    required String title,
    required String body,
    required ReminderPrefs prefs,
    String dedupKey = '',
    bool bypassQuietHours = false,
  }) async {
    if (kIsWeb) return;
    await initialize();
    if (!bypassQuietHours && isWithinQuietHours(prefs)) return;
    if (dedupKey.isNotEmpty && await _isDuplicateAlert(dedupKey)) return;

    final channelId = await resolveChannelId(prefs);
    final isSilent = prefs.notificationSound == 'silent';
    await _plugin.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Samay Alerts',
          importance: isSilent ? Importance.defaultImportance : Importance.max,
          priority: isSilent ? Priority.defaultPriority : Priority.high,
          playSound: !isSilent,
        ),
      ),
    );
  }

  Future<int> syncUpcomingDeadlineAlerts({
    required List<DeadlineItem> deadlines,
    required Map<String, bool> courseAlerts,
    required ReminderPrefs prefs,
    String? userRoomId,
    UserRole role = UserRole.student,
  }) async {
    if (kIsWeb) return 0;
    await initialize();
    if (!_pluginReady) return 0;

    try {
      await _plugin.cancelAll();
    } catch (_) {}

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final channelId = await resolveChannelId(prefs);
    final isSilent = prefs.notificationSound == 'silent';

    final candidates =
        <({int id, String title, String body, int triggerAt, bool urgent})>[];

    for (final d in deadlines) {
      if (d.completed || d.dueAt <= nowMs) continue;
      if (role != UserRole.admin &&
          userRoomId != null &&
          d.roomId != null &&
          d.roomId != userRoomId) {
        continue;
      }
      if (courseAlerts[d.courseCode] == false) continue;

      if (prefs.before24h) {
        final t24 = d.dueAt - 24 * 3600000;
        if (t24 > nowMs + 60000) {
          candidates.add((
            id: '${d.id}:24h'.hashCode & 0x7fffffff,
            title: '24h Left • ${d.courseCode}',
            body: '${d.title} is due tomorrow.',
            triggerAt: t24,
            urgent: false,
          ));
        }
      }
      if (prefs.before2h) {
        final t2 = d.dueAt - 2 * 3600000;
        if (t2 > nowMs + 60000) {
          candidates.add((
            id: '${d.id}:2h'.hashCode & 0x7fffffff,
            title: '2h Remaining • ${d.courseCode}',
            body: '${d.title} is due in 2 hours.',
            triggerAt: t2,
            urgent: true,
          ));
        }
      }
      if (prefs.before24h || prefs.before2h) {
        final t15m = d.dueAt - 15 * 60000;
        if (t15m > nowMs + 30000) {
          candidates.add((
            id: '${d.id}:15m'.hashCode & 0x7fffffff,
            title: 'Final 15m • ${d.courseCode}',
            body: '${d.title} closes in 15 minutes!',
            triggerAt: t15m,
            urgent: true,
          ));
        }
      }
    }

    candidates.sort((a, b) => a.triggerAt.compareTo(b.triggerAt));
    final capped = candidates.take(_maxScheduledReminders).toList();

    var exactCount = 0;
    var scheduled = 0;
    for (final item in capped) {
      final useAlarmClock = item.urgent && exactCount < 4;
      if (useAlarmClock) exactCount += 1;
      try {
        await _plugin.zonedSchedule(
          id: item.id,
          title: item.title,
          body: item.body,
          scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(
            tz.local,
            item.triggerAt,
          ),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              'Samay Deadline Reminders',
              importance: isSilent
                  ? Importance.defaultImportance
                  : Importance.max,
              priority: isSilent ? Priority.defaultPriority : Priority.high,
              playSound: !isSilent,
            ),
          ),
          androidScheduleMode: useAlarmClock
              ? AndroidScheduleMode.alarmClock
              : AndroidScheduleMode.inexactAllowWhileIdle,
        );
        scheduled += 1;
      } catch (_) {}
    }
    return math.min(scheduled, _maxScheduledReminders);
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return true;
    await initialize();
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await androidImpl?.requestNotificationsPermission() ?? true;
  }

  Future<String?> getFcmDeviceToken() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      await FirebaseMessaging.instance.requestPermission();
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }
}
