import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/services/academic_service.dart';
import '../../../utils/app_version.dart';
import '../state/app_controller.dart';
import 'motion_primitives.dart';

class PatchUpdateModal extends StatelessWidget {
  const PatchUpdateModal({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final upd = app.activePatchUpdate;
    if (upd == null ||
        isPopupVersionLabel(upd.versionLabel) ||
        upd.downloadUrl.startsWith('none://')) {
      return const SizedBox.shrink();
    }

    final tokens = app.tokens;
    final pct = (app.otaProgress * 100).round();
    final isDownloading = app.otaStage == OtaUpdateStage.downloading;

    return ColoredBox(
      color: const Color(0xBD000000),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: MotionModalEntrance(
              child: Material(
                color: tokens.surface,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: tokens.accentBorder),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: tokens.accentSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            LucideIcons.sparkles,
                            size: 18,
                            color: tokens.accentText,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'APK UPDATE ${upd.versionLabel}',
                                style: app.fontStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.accentText,
                                ),
                              ),
                              Text(
                                upd.title,
                                style: app.fontStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.inkPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'v${app.installedAppVersion} → ${upd.versionLabel}',
                      style: app.fontStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: tokens.inkSecondary,
                        mono: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      upd.message,
                      style: app.fontStyle(
                        fontSize: 13.5,
                        color: tokens.inkBody,
                        height: 1.4,
                      ),
                    ),
                    if (isDownloading) ...[
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: app.otaProgress > 0 ? app.otaProgress : null,
                        color: tokens.accent,
                        backgroundColor: tokens.chipFill,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Downloading APK • $pct%',
                        style: app.fontStyle(
                          fontSize: 11.5,
                          color: tokens.inkMuted,
                          tabularNums: true,
                        ),
                      ),
                    ],
                    if (app.apkNeedsPermission) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: tokens.dueSoonStatus.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: tokens.dueSoonStatus.border),
                        ),
                        child: Text(
                          'Enable "Install unknown apps" for Samay in Android Settings, then tap Install APK Now.',
                          style: app.fontStyle(
                            fontSize: 12,
                            color: tokens.dueSoonStatus.text,
                          ),
                        ),
                      ),
                    ],
                    if (app.otaError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: tokens.urgentStatus.bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: tokens.urgentStatus.border),
                        ),
                        child: Text(
                          app.otaError!,
                          style: app.fontStyle(
                            fontSize: 12,
                            color: tokens.urgentStatus.text,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (!isDownloading)
                          TextButton(
                            onPressed: () => app.dismissPatchUpdate(true),
                            child: Text(
                              'Later',
                              style: app.fontStyle(
                                fontSize: 13,
                                color: tokens.inkSecondary,
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        if (app.apkNeedsPermission)
                          OutlinedButton(
                            onPressed: app.openApkInstallPermissionSettings,
                            child: const Text('Settings'),
                          ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: tokens.accent,
                            foregroundColor: tokens.accentInk,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: isDownloading
                              ? null
                              : () async {
                                  if (app.apkNeedsPermission) {
                                    await app.installReadyApkNow();
                                  } else if (app.apkUpdater.isSupported) {
                                    await app.startApkUpdateInstall(upd);
                                  } else {
                                    final safeUrl = sanitizeRemoteHttpUrl(
                                      upd.downloadUrl,
                                    );
                                    if (safeUrl != null) {
                                      await launchUrl(
                                        Uri.parse(safeUrl),
                                        mode: LaunchMode.externalApplication,
                                      );
                                    }
                                  }
                                },
                          icon: Icon(
                            isDownloading
                                ? LucideIcons.loaderCircle
                                : LucideIcons.download,
                            size: 15,
                          ),
                          label: Text(
                            app.apkNeedsPermission
                                ? 'Install APK Now'
                                : (app.apkUpdater.isSupported
                                      ? 'Download & Install'
                                      : 'Download APK'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
