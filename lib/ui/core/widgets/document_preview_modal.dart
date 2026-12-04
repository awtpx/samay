import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/services/academic_service.dart';
import '../../../data/services/offline_asset_service.dart';
import '../../../domain/models/academic_models.dart';
import '../state/app_controller.dart';

class DocumentPreviewModal extends StatefulWidget {
  const DocumentPreviewModal({super.key});

  @override
  State<DocumentPreviewModal> createState() => _DocumentPreviewModalState();
}

class _DocumentPreviewModalState extends State<DocumentPreviewModal> {
  String? _lastAssetId;
  int _pageIndex = 0;
  OfflineAssetRecord? _cachedRecord;
  bool _savingOffline = false;
  bool _opening = false;

  void _syncAssetState(AppController app, AssetItem asset) {
    if (_lastAssetId == asset.id) return;
    _lastAssetId = asset.id;
    _pageIndex = 0;
    _cachedRecord = null;
    _savingOffline = false;
    if (!kIsWeb) {
      Future.microtask(() async {
        final rec = await app.offlineAssets.getCachedAssetRecord(asset.id);
        if (!mounted || _lastAssetId != asset.id) return;
        if (rec != null) {
          setState(() => _cachedRecord = rec);
          app.markAssetOfflineCached(asset.id);
        } else if (asset.fileUrl != null && asset.fileUrl!.isNotEmpty) {
          setState(() => _savingOffline = true);
          final dl = await app.offlineAssets.ensureAssetDownloadedOffline(asset);
          if (!mounted || _lastAssetId != asset.id) return;
          setState(() {
            _savingOffline = false;
            _cachedRecord = dl;
          });
          if (dl != null) app.markAssetOfflineCached(asset.id);
        }
      });
    }
  }

  Future<void> _openAssetFile(AppController app, AssetItem asset) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      if (!kIsWeb && app.apkUpdater.isSupported) {
        var rec = _cachedRecord ??
            await app.offlineAssets.getCachedAssetRecord(asset.id);
        if (rec == null &&
            asset.fileUrl != null &&
            asset.fileUrl!.isNotEmpty) {
          rec = await app.offlineAssets.ensureAssetDownloadedOffline(asset);
          if (rec != null) {
            app.markAssetOfflineCached(asset.id);
          }
        }
        if (rec != null) {
          final opened = await app.apkUpdater.openOfflineLocalFile(
            rec.localUri,
            rec.mimeType,
          );
          if (opened) return;
        }
      }

      final safeUrl = sanitizeRemoteHttpUrl(asset.fileUrl);
      if (safeUrl != null) {
        await launchUrl(
          Uri.parse(safeUrl),
          mode: LaunchMode.externalApplication,
        );
      } else {
        app.showToast('No remote file URL attached to this resource', isSuccess: false);
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  IconData _iconForFileType(AssetFileType type) {
    switch (type) {
      case AssetFileType.zip:
        return LucideIcons.fileArchive;
      case AssetFileType.docx:
        return LucideIcons.fileSpreadsheet;
      case AssetFileType.ppt:
        return LucideIcons.presentation;
      case AssetFileType.video:
        return LucideIcons.film;
      case AssetFileType.image:
        return LucideIcons.image;
      case AssetFileType.pdf:
        return LucideIcons.fileText;
      case AssetFileType.file:
        return LucideIcons.file;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final asset = app.previewAsset;
    if (asset == null) {
      _lastAssetId = null;
      return const SizedBox.shrink();
    }
    _syncAssetState(app, asset);

    final tokens = app.tokens;
    final pages = asset.previewPages.isNotEmpty
        ? asset.previewPages
        : [
            DocumentPreviewPage(
              pageNumber: 1,
              sectionTag: '${asset.courseCode} • ${asset.subject.toUpperCase()}',
              heading: asset.title,
              body: asset.summary.isNotEmpty
                  ? asset.summary
                  : 'Academic study asset ready for offline viewing.',
              bullets: const [],
            ),
          ];
    final safeIdx = _pageIndex.clamp(0, pages.length - 1);
    final currentPage = pages[safeIdx];
    final safeImageUrl = sanitizeRemoteHttpUrl(asset.fileUrl);

    return Material(
      color: tokens.canvas,
      child: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: BoxDecoration(
                color: tokens.surface,
                border: Border(
                  bottom: BorderSide(color: tokens.surfaceBorder),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: tokens.accentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      _iconForFileType(asset.fileType),
                      size: 18,
                      color: tokens.accentText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          asset.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: app.fontStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: tokens.inkPrimary,
                          ),
                        ),
                        Text(
                          '${asset.courseCode} • ${asset.fileType.wireValue} • ${asset.sizeLabel}',
                          style: app.fontStyle(
                            fontSize: 12,
                            color: tokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: app.closePreviewAsset,
                    icon: Icon(LucideIcons.x, color: tokens.inkSecondary),
                  ),
                ],
              ),
            ),
            // Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Metadata Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: tokens.surfaceBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.chipFill,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  asset.category.wireValue,
                                  style: app.fontStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: tokens.inkSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Icon(
                                      asset.uploaderRole == UploaderRole.faculty
                                          ? LucideIcons.shieldCheck
                                          : LucideIcons.user,
                                      size: 13,
                                      color: tokens.accentText,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        '${asset.uploaderName} • ${asset.uploadedAt}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.end,
                                        style: app.fontStyle(
                                          fontSize: 11.5,
                                          color: tokens.inkMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (asset.summary.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              asset.summary,
                              style: app.fontStyle(
                                fontSize: 13.5,
                                color: tokens.inkBody,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (asset.fileType == AssetFileType.image &&
                        safeImageUrl != null) ...[
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          safeImageUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    // Document Page Canvas
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: tokens.surfaceBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  currentPage.sectionTag,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: app.fontStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.accentText,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'PAGE ${safeIdx + 1} / ${pages.length}',
                                style: app.fontStyle(
                                  fontSize: 11,
                                  color: tokens.inkMuted,
                                  mono: true,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            currentPage.heading,
                            style: app.fontStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            currentPage.body,
                            style: app.fontStyle(
                              fontSize: 14,
                              color: tokens.inkBody,
                              height: 1.5,
                            ),
                          ),
                          if (currentPage.bullets.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ...currentPage.bullets.map(
                              (b) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '•  ',
                                      style: app.fontStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: tokens.accentText,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        b,
                                        style: app.fontStyle(
                                          fontSize: 13.5,
                                          color: tokens.inkBody,
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (currentPage.codeBlock != null &&
                              currentPage.codeBlock!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: tokens.heroBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: tokens.heroBorder),
                              ),
                              child: SelectableText(
                                currentPage.codeBlock!,
                                style: app.fontStyle(
                                  fontSize: 12,
                                  color: tokens.heroText,
                                  mono: true,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (pages.length > 1) ...[
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: safeIdx > 0
                                ? () => setState(() => _pageIndex = safeIdx - 1)
                                : null,
                            icon: const Icon(LucideIcons.chevronLeft, size: 15),
                            label: const Text('Prev'),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${safeIdx + 1} / ${pages.length}',
                            style: app.fontStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: tokens.inkSecondary,
                              tabularNums: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            onPressed: safeIdx < pages.length - 1
                                ? () => setState(() => _pageIndex = safeIdx + 1)
                                : null,
                            icon: const Icon(
                              LucideIcons.chevronRight,
                              size: 15,
                            ),
                            label: const Text('Next'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Bottom Bar
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: tokens.surface,
                border: Border(top: BorderSide(color: tokens.surfaceBorder)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _cachedRecord != null
                            ? tokens.completedStatus.text
                            : tokens.inkPrimary,
                        side: BorderSide(
                          color: _cachedRecord != null
                              ? tokens.completedStatus.border
                              : tokens.surfaceBorder,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 15,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: (_opening || _savingOffline)
                          ? null
                          : () => _openAssetFile(app, asset),
                      icon: Icon(
                        _cachedRecord != null
                            ? LucideIcons.externalLink
                            : (_savingOffline
                                  ? LucideIcons.download
                                  : LucideIcons.externalLink),
                        size: 16,
                      ),
                      label: Text(
                        _savingOffline
                            ? 'Saving...'
                            : _opening
                            ? 'Opening...'
                            : _cachedRecord != null
                            ? 'Open Offline'
                            : 'Open File',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.accent,
                        foregroundColor: tokens.accentInk,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 15,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: app.closePreviewAsset,
                      icon: const Icon(LucideIcons.circleCheck, size: 16),
                      label: const Text('Close Reader'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
