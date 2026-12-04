import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ReliabilityPermissionStatus {
  const ReliabilityPermissionStatus({
    required this.platform,
    required this.androidApi,
    required this.manufacturer,
    required this.brand,
    required this.notificationsAllowed,
    required this.ignoringBatteryOptimizations,
    required this.exactAlarmsAllowed,
    required this.needsAutoStartHint,
  });

  final String platform;
  final int androidApi;
  final String manufacturer;
  final String brand;
  final bool notificationsAllowed;
  final bool ignoringBatteryOptimizations;
  final bool exactAlarmsAllowed;
  final bool needsAutoStartHint;

  bool get allCriticalAllowed => notificationsAllowed && exactAlarmsAllowed;

  factory ReliabilityPermissionStatus.fromMap(Map<Object?, Object?> map) {
    return ReliabilityPermissionStatus(
      platform: map['platform']?.toString() ?? 'android',
      androidApi: (map['androidApi'] as num?)?.toInt() ?? 0,
      manufacturer: map['manufacturer']?.toString() ?? '',
      brand: map['brand']?.toString() ?? '',
      notificationsAllowed: map['notificationsAllowed'] == true,
      ignoringBatteryOptimizations:
          map['ignoringBatteryOptimizations'] == true,
      exactAlarmsAllowed: map['exactAlarmsAllowed'] == true,
      needsAutoStartHint: map['needsAutoStartHint'] == true,
    );
  }

  static const ReliabilityPermissionStatus webDefault =
      ReliabilityPermissionStatus(
        platform: 'web',
        androidApi: 0,
        manufacturer: 'Web',
        brand: 'Browser',
        notificationsAllowed: true,
        ignoringBatteryOptimizations: true,
        exactAlarmsAllowed: true,
        needsAutoStartHint: false,
      );
}

class DeviceReliabilityService {
  static const MethodChannel _channel = MethodChannel(
    'fastanchor.samay/device_reliability',
  );

  bool get _isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<ReliabilityPermissionStatus> getReliabilityStatus() async {
    if (!_isAndroidNative) {
      return ReliabilityPermissionStatus.webDefault;
    }
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'getReliabilityStatus',
      );
      if (result != null) {
        return ReliabilityPermissionStatus.fromMap(result);
      }
    } catch (_) {}
    return const ReliabilityPermissionStatus(
      platform: 'android',
      androidApi: 33,
      manufacturer: '',
      brand: '',
      notificationsAllowed: false,
      ignoringBatteryOptimizations: false,
      exactAlarmsAllowed: false,
      needsAutoStartHint: false,
    );
  }

  Future<bool> requestExactAlarmPermission() async {
    if (!_isAndroidNative) return true;
    try {
      return await _channel.invokeMethod<bool>(
            'requestExactAlarmPermission',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAutoStartSettings() async {
    if (!_isAndroidNative) return false;
    try {
      return await _channel.invokeMethod<bool>('openAutoStartSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openNotificationSettings() async {
    if (!_isAndroidNative) return false;
    try {
      return await _channel.invokeMethod<bool>('openNotificationSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> ensureCustomSoundChannel(
    String channelId,
    String channelName,
    String soundUri,
  ) async {
    if (!_isAndroidNative) return channelId;
    try {
      return await _channel.invokeMethod<String>('ensureCustomSoundChannel', {
        'channelId': channelId,
        'channelName': channelName,
        'soundUri': soundUri,
      });
    } catch (_) {
      return null;
    }
  }

  Future<bool> playNotificationSoundPreview(
    String soundId, {
    String? customSoundUri,
  }) async {
    if (!_isAndroidNative) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'playNotificationSoundPreview',
            {
              'soundId': soundId,
              if (customSoundUri != null) 'customSoundUri': customSoundUri,
            },
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> encryptSecret(String plaintext) async {
    if (!_isAndroidNative) return null;
    try {
      return await _channel.invokeMethod<String>('encryptSecret', {
        'plaintext': plaintext,
      });
    } catch (_) {
      return null;
    }
  }

  Future<String?> decryptSecret(String payload) async {
    if (!_isAndroidNative) return null;
    try {
      return await _channel.invokeMethod<String>('decryptSecret', {
        'payload': payload,
      });
    } catch (_) {
      return null;
    }
  }
}
