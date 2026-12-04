import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/academic_models.dart';
import 'offline_asset_stub.dart'
    if (dart.library.io) 'offline_asset_io.dart'
    as platform_assets;

class OfflineAssetRecord {
  const OfflineAssetRecord({
    required this.assetId,
    required this.localUri,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.cachedAt,
  });

  final String assetId;
  final String localUri;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final int cachedAt;

  factory OfflineAssetRecord.fromJson(Map<String, dynamic> json) =>
      OfflineAssetRecord(
        assetId: json['assetId']?.toString() ?? '',
        localUri: json['localUri']?.toString() ?? '',
        fileName: json['fileName']?.toString() ?? '',
        mimeType: json['mimeType']?.toString() ?? '*/*',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        cachedAt: (json['cachedAt'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
    'assetId': assetId,
    'localUri': localUri,
    'fileName': fileName,
    'mimeType': mimeType,
    'sizeBytes': sizeBytes,
    'cachedAt': cachedAt,
  };
}

class OfflineAssetService {
  static const String _indexKey = '@samay:offline-assets:v1';
  static final Map<String, Future<OfflineAssetRecord?>> _inFlight = {};

  Future<Map<String, OfflineAssetRecord>> _readIndex() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_indexKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      final result = <String, OfflineAssetRecord>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          result[entry.key] = OfflineAssetRecord.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeIndex(Map<String, OfflineAssetRecord> index) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode({
        for (final e in index.entries) e.key: e.value.toJson(),
      });
      await prefs.setString(_indexKey, encoded);
    } catch (_) {}
  }

  Future<Set<String>> getCachedAssetIds() async {
    if (kIsWeb) return <String>{};
    final index = await _readIndex();
    final valid = <String>{};
    var changed = false;
    final nextIndex = <String, OfflineAssetRecord>{};

    for (final entry in index.entries) {
      final exists = await platform_assets.localFileExistsWithSize(
        entry.value.localUri,
      );
      if (exists) {
        valid.add(entry.key);
        nextIndex[entry.key] = entry.value;
      } else {
        changed = true;
      }
    }
    if (changed) {
      await _writeIndex(nextIndex);
    }
    return valid;
  }

  Future<OfflineAssetRecord?> getCachedAssetRecord(String assetId) async {
    if (kIsWeb) return null;
    final index = await _readIndex();
    final rec = index[assetId];
    if (rec == null) return null;
    final exists = await platform_assets.localFileExistsWithSize(rec.localUri);
    if (!exists) {
      index.remove(assetId);
      await _writeIndex(index);
      return null;
    }
    return rec;
  }

  Future<OfflineAssetRecord?> ensureAssetDownloadedOffline(
    AssetItem asset,
  ) async {
    if (kIsWeb || asset.fileUrl == null || asset.fileUrl!.trim().isEmpty) {
      return null;
    }
    final existing = await getCachedAssetRecord(asset.id);
    if (existing != null) return existing;

    final pending = _inFlight[asset.id];
    if (pending != null) return pending;

    final future = _downloadAndIndex(asset);
    _inFlight[asset.id] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(asset.id);
    }
  }

  Future<OfflineAssetRecord?> _downloadAndIndex(AssetItem asset) async {
    final fileUrl = asset.fileUrl?.trim();
    if (fileUrl == null || fileUrl.isEmpty) return null;
    final mime = inferMimeTypeFromAsset(asset.fileType, fileUrl);
    final ext = _inferExtension(fileUrl, asset.fileType);
    final safeId = asset.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final safeTitle = asset.title
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final trimmedTitle = safeTitle.length > 40
        ? safeTitle.substring(0, 40)
        : safeTitle;
    final fileName = '$safeId-$trimmedTitle$ext';

    final downloaded = await platform_assets.downloadAssetToOfflineDir(
      url: fileUrl,
      fileName: fileName,
    );
    if (downloaded == null) return null;

    final record = OfflineAssetRecord(
      assetId: asset.id,
      localUri: downloaded.localPath,
      fileName: fileName,
      mimeType: mime,
      sizeBytes: downloaded.sizeBytes,
      cachedAt: DateTime.now().millisecondsSinceEpoch,
    );
    final index = await _readIndex();
    index[asset.id] = record;
    await _writeIndex(index);
    return record;
  }

  Future<void> removeCachedAssetFile(String assetId) async {
    if (kIsWeb) return;
    final index = await _readIndex();
    final rec = index.remove(assetId);
    if (rec != null) {
      await platform_assets.deleteLocalFile(rec.localUri);
      await _writeIndex(index);
    }
  }

  String _inferExtension(String url, AssetFileType type) {
    final clean = url.split('?').first.toLowerCase();
    final dotIdx = clean.lastIndexOf('.');
    if (dotIdx != -1 && clean.length - dotIdx <= 6) {
      return clean.substring(dotIdx);
    }
    switch (type) {
      case AssetFileType.pdf:
        return '.pdf';
      case AssetFileType.zip:
        return '.zip';
      case AssetFileType.docx:
        return '.docx';
      case AssetFileType.ppt:
        return '.pptx';
      case AssetFileType.video:
        return '.mp4';
      case AssetFileType.image:
        return '.jpg';
      case AssetFileType.file:
        return '.bin';
    }
  }
}
