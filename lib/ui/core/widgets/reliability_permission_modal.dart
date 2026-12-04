import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import 'motion_primitives.dart';

class ReliabilityPermissionModal extends StatelessWidget {
  const ReliabilityPermissionModal({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    if (!app.reliabilityPromptVisible) return const SizedBox.shrink();

    final tokens = app.tokens;
    final status = app.reliabilityStatus;
    final allReady = status?.allCriticalAllowed ?? false;

    return ColoredBox(
      color: const Color(0x940F172A),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: MotionModalEntrance(
              child: Material(
                color: tokens.surface,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: allReady
                        ? const Color(0x4D16A34A)
                        : tokens.accentBorder,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: allReady
                                ? const Color(0x1F16A34A)
                                : tokens.accentSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            allReady
                                ? LucideIcons.shieldCheck
                                : LucideIcons.bellRing,
                            size: 18,
                            color: allReady
                                ? const Color(0xFF16A34A)
                                : tokens.accentText,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            allReady
                                ? 'NOTIFICATIONS READY'
                                : 'ALERTS & REMINDERS SETUP',
                            style: app.fontStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _PermissionRow(
                      title: 'Phone Notifications',
                      subtitle: 'Required for deadline reminders & room alerts',
                      allowed: status?.notificationsAllowed ?? false,
                      onAllow: () =>
                          app.requestReliabilityPermission('notifications'),
                    ),
                    const SizedBox(height: 10),
                    _PermissionRow(
                      title: 'Exact Deadline Alarms',
                      subtitle:
                          'Wakes device precisely 2h & 15m before submission',
                      allowed: status?.exactAlarmsAllowed ?? false,
                      onAllow: () =>
                          app.requestReliabilityPermission('exact-alarm'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: allReady
                            ? const Color(0xFF16A34A)
                            : tokens.accent,
                        foregroundColor: allReady
                            ? Colors.white
                            : tokens.accentInk,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () {
                        if (allReady) {
                          app.dismissReliabilityPrompt(0);
                        } else {
                          app.requestReliabilityPermission('next');
                        }
                      },
                      child: Text(
                        allReady
                            ? 'All Critical Permissions Allowed'
                            : 'Allow Required Permissions',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: app.checkingReliability
                              ? null
                              : () => app.refreshReliabilityStatus(false),
                          icon: const Icon(LucideIcons.refreshCw, size: 14),
                          label: const Text('Re-Check Status'),
                        ),
                        if (!allReady)
                          TextButton(
                            onPressed: () => app.dismissReliabilityPrompt(24),
                            child: Text(
                              'Remind Later',
                              style: app.fontStyle(
                                fontSize: 12.5,
                                color: tokens.inkSecondary,
                              ),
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

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.title,
    required this.subtitle,
    required this.allowed,
    required this.onAllow,
  });

  final String title;
  final String subtitle;
  final bool allowed;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.surfaceBorder),
      ),
      child: Row(
        children: [
          Icon(
            allowed ? LucideIcons.circleCheck : LucideIcons.shieldAlert,
            size: 18,
            color: allowed ? tokens.completedStatus.text : tokens.dueSoonStatus.text,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: app.fontStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.inkPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: app.fontStyle(
                    fontSize: 11.5,
                    color: tokens.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (!allowed)
            TextButton(
              onPressed: onAllow,
              child: const Text('Allow'),
            )
          else
            Text(
              'Allowed',
              style: app.fontStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: tokens.completedStatus.text,
              ),
            ),
        ],
      ),
    );
  }
}
