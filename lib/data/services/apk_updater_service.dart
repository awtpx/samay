import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ApkInstallResult {
  const ApkInstallResult({
    required this.status,
    this.filePath,
    this.error,
  });

  /// 'installer_launched' | 'permission_required' | 'unsupported' | 'error'
  final String status;
  final String? filePath;
  final String? error;
}

class ApkUpdaterService {
  static const MethodChannel _channel = MethodChannel(
    'fastanchor.samay/apk_updater',
  );
  static const EventChannel _progressChannel = EventChannel(
    'fastanchor.samay/apk_download_progress',
  );

  static const Set<String> _trustedApkHosts = {
    'github.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
    'github-releases.githubusercontent.com',
    'ynqykzhfetywtfekjgri.supabase.co',
  };

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool isTrustedApkUrl(String? rawUrl) {
    final value = (rawUrl ?? '').trim();
    if (value.isEmpty) return false;
    final parsed = Uri.tryParse(value);
    if (parsed == null || parsed.scheme.toLowerCase() != 'https') return false;
    if (parsed.userInfo.isNotEmpty) return false;
    if (parsed.hasPort && parsed.port != 443) return false;
    final host = parsed.host.toLowerCase();
    if (!_trustedApkHosts.contains(host)) return false;
    if (host == 'github.com') {
      final path = parsed.path.toLowerCase();
      if (!path.startsWith('/awtpx/samay/') && path != '/awtpx/samay') {
        return false;
      }
      if (parsed.pathSegments.any((s) => s == '.' || s == '..')) {
        return false;
      }
    }
    return true;
  }

  static bool isDirectApkDownloadUrl(String? rawUrl) {
    if (!isTrustedApkUrl(rawUrl)) return false;
    final lower = rawUrl!.trim().toLowerCase();
    return lower.endsWith('.apk') ||
        lower.contains('.apk?') ||
        lower.contains('/releases/download/') ||
        lower.contains('/releases/latest');
  }

  Future<bool> canInstallUnknownApps() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('canRequestPackageInstalls') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openInstallUnknownAppsSettings() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'openInstallUnknownAppsSettings',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<ApkInstallResult> downloadAndInstallApk(
    String url, {
    String? versionLabel,
    void Function(double progress)? onProgress,
  }) async {
    if (!isSupported) {
      return const ApkInstallResult(status: 'unsupported');
    }
    if (!isTrustedApkUrl(url)) {
      return const ApkInstallResult(
        status: 'error',
        error: 'Untrusted APK download URL.',
      );
    }

    StreamSubscription<dynamic>? sub;
    if (onProgress != null) {
      sub = _progressChannel.receiveBroadcastStream().listen((event) {
        if (event is Map) {
          final p = (event['progress'] as num?)?.toDouble();
          if (p != null && p.isFinite) {
            onProgress(p.clamp(0.0, 1.0));
          }
        }
      }, onError: (_) {});
    }

    try {
      final safeVer = (versionLabel ?? 'latest')
          .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final fileName = 'Samay-$safeVer.apk';
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'downloadAndInstallApk',
        {'url': url.trim(), 'fileName': fileName},
      );
      final status = result?['status']?.toString() ?? 'error';
      final filePath = result?['filePath']?.toString();
      final err = result?['error']?.toString();
      return ApkInstallResult(status: status, filePath: filePath, error: err);
    } on PlatformException catch (e) {
      return ApkInstallResult(
        status: 'error',
        error: e.message ?? 'APK download failed.',
      );
    } catch (e) {
      return ApkInstallResult(status: 'error', error: e.toString());
    } finally {
      await sub?.cancel();
    }
  }

  Future<ApkInstallResult> installDownloadedApkFile(String filePath) async {
    if (!isSupported) {
      return const ApkInstallResult(status: 'unsupported');
    }
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'installApkFile',
        {'filePath': filePath},
      );
      return ApkInstallResult(
        status: result?['status']?.toString() ?? 'error',
        filePath: filePath,
        error: result?['error']?.toString(),
      );
    } on PlatformException catch (e) {
      return ApkInstallResult(
        status: 'error',
        filePath: filePath,
        error: e.message ?? 'Could not launch package installer.',
      );
    } catch (e) {
      return ApkInstallResult(
        status: 'error',
        filePath: filePath,
        error: e.toString(),
      );
    }
  }

  Future<bool> openOfflineLocalFile(String filePath, String mimeType) async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('openLocalFile', {
            'filePath': filePath,
            'mimeType': mimeType,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> shareCalendarIcs(String fileName, String content) async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('shareCalendarIcs', {
            'fileName': fileName,
            'content': content,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
