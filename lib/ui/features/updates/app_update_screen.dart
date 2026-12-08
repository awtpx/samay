import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/services/academic_service.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/samay_logo.dart';
import '../../core/widgets/study_illustrations.dart';

class AppUpdateScreen extends StatelessWidget {
  const AppUpdateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final target = app.apkUpdateTarget ?? app.pendingApkUpdate;
    final stage = app.otaStage;
    final pct = (app.otaProgress * 100).round();
    final isLocked = app.pendingApkUpdate != null && !app.apkNeedsPermission;

    final steps = [
      (
        label: 'Checking Release Manifest',
        done: stage.index > OtaUpdateStage.checking.index,
      ),
      (
        label: 'Downloading Signed APK',
        done: stage.index > OtaUpdateStage.downloading.index,
      ),
      (
        label: 'Verifying Signing Certificate',
        done: stage == OtaUpdateStage.ready,
      ),
      (label: 'Ready to Install', done: stage == OtaUpdateStage.ready),
    ];

    return PopScope(
      canPop: !isLocked,
      child: Scaffold(
        backgroundColor: tokens.canvas,
        body: Stack(
          children: [
            const AtomBackground(),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (!isLocked)
                              IconButton(
                                onPressed: app.dismissUpdateScreen,
                                icon: Icon(
                                  LucideIcons.arrowLeft,
                                  color: tokens.inkPrimary,
                                ),
                              ),
                            const SamayLogo(size: 24),
                            const SizedBox(width: 8),
                            Text(
                              'App Update',
                              style: app.fontStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.chipFill,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'v${app.installedAppDisplayVersion}',
                                style: app.fontStyle(
                                  fontSize: 11.5,
                                  color: tokens.inkSecondary,
                                  mono: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: tokens.surface,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: tokens.surfaceBorder),
                          ),
                          child: Column(
                            children: [
                              if (stage == OtaUpdateStage.error)
                                Icon(
                                  LucideIcons.triangleAlert,
                                  size: 48,
                                  color: tokens.urgentStatus.text,
                                )
                              else if (stage == OtaUpdateStage.ready ||
                                  stage == OtaUpdateStage.upToDate)
                                Icon(
                                  LucideIcons.circleCheck,
                                  size: 48,
                                  color: tokens.completedStatus.text,
                                )
                              else
                                const CartoonUpdateBuddy(size: 78),
                              const SizedBox(height: 12),
                              Text(
                                target?.title ?? 'Samay Update',
                                textAlign: TextAlign.center,
                                style: app.fontStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                stage == OtaUpdateStage.error
                                    ? (app.otaError ?? 'Update failed')
                                    : app.apkNeedsPermission
                                        ? 'Enable "Allow from this source" in Android Settings — Samay will continue installing automatically when you return.'
                                        : (target?.message ??
                                              'Preparing update package...'),
                                textAlign: TextAlign.center,
                                style: app.fontStyle(
                                  fontSize: 13,
                                  color: stage == OtaUpdateStage.error
                                      ? tokens.urgentStatus.text
                                      : tokens.inkSecondary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              LinearProgressIndicator(
                                value: stage == OtaUpdateStage.downloading
                                    ? app.otaProgress
                                    : (stage == OtaUpdateStage.ready ? 1 : null),
                                color: tokens.accent,
                                backgroundColor: tokens.chipFill,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$pct%',
                                style: app.fontStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.accentText,
                                  tabularNums: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: tokens.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: tokens.surfaceBorder),
                          ),
                          child: Column(
                            children: steps.asMap().entries.map((e) {
                              final s = e.value;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  children: [
                                    Icon(
                                      s.done
                                          ? LucideIcons.circleCheck
                                          : LucideIcons.circle,
                                      size: 16,
                                      color: s.done
                                          ? tokens.completedStatus.text
                                          : tokens.inkMuted,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      s.label,
                                      style: app.fontStyle(
                                        fontSize: 13,
                                        fontWeight: s.done
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: s.done
                                            ? tokens.inkPrimary
                                            : tokens.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (app.apkNeedsPermission) ...[
                          FilledButton(
                            onPressed: app.openApkInstallPermissionSettings,
                            child: const Text('Open Permission Settings'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: app.installReadyApkNow,
                            child: const Text('Install APK Now'),
                          ),
                        ] else if (stage == OtaUpdateStage.error &&
                            target != null) ...[
                          if ((app.otaError ?? '')
                              .toLowerCase()
                              .contains('signature')) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: tokens.dueSoonStatus.bg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: tokens.dueSoonStatus.border,
                                ),
                              ),
                              child: Text(
                                'One-time verified signature migration: uninstall this older preview build first, then install the new APK via the browser button below. Future updates will install automatically.',
                                textAlign: TextAlign.center,
                                style: app.fontStyle(
                                  fontSize: 12,
                                  color: tokens.dueSoonStatus.text,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          FilledButton(
                            onPressed: () => app.startApkUpdateInstall(target),
                            child: const Text('Retry Update'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () {
                              final url = sanitizeRemoteHttpUrl(
                                target.downloadUrl,
                              );
                              if (url != null) {
                                launchUrl(
                                  Uri.parse(url),
                                  mode: LaunchMode.externalApplication,
                                );
                              }
                            },
                            child: const Text('Download APK in Browser'),
                          ),
                        ],
                        if (!isLocked) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: app.dismissUpdateScreen,
                            child: const Text('Back to App'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
