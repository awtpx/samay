import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/services/academic_service.dart';
import '../../../domain/models/academic_models.dart';
import '../state/app_controller.dart';
import '../theme/app_tokens.dart';
import 'motion_primitives.dart';

class AdminBroadcastModal extends StatelessWidget {
  const AdminBroadcastModal({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final popup = app.activeAdminPopup;
    if (popup == null) return const SizedBox.shrink();

    final tokens = app.tokens;
    final (
      SemanticStatusToken palette,
      IconData icon,
      String badgeLabel,
    ) = switch (popup.severity) {
      AdminPopupSeverity.urgent => (
        tokens.urgentStatus,
        LucideIcons.triangleAlert,
        'URGENT NOTICE',
      ),
      AdminPopupSeverity.important => (
        tokens.dueSoonStatus,
        LucideIcons.sparkles,
        'IMPORTANT MESSAGE',
      ),
      AdminPopupSeverity.info => (
        SemanticStatusToken(
          text: tokens.accentText,
          bg: tokens.accentSoft,
          border: tokens.accentBorder,
        ),
        LucideIcons.megaphone,
        'SAMAY ANNOUNCEMENT',
      ),
    };

    final safeActionUrl = sanitizeRemoteHttpUrl(popup.actionUrl);
    final safeImageUrl = sanitizeRemoteHttpUrl(popup.imageUrl);
    final btnColor = popup.severity == AdminPopupSeverity.urgent
        ? palette.text
        : tokens.accent;
    final btnInk = getContrastingTextColor(btnColor);

    return ColoredBox(
      color: const Color(0xB8000000),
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
                  border: Border.all(color: palette.border),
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
                            color: palette.bg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Icon(icon, size: 18, color: palette.text),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                badgeLabel,
                                style: app.fontStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.text,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              Text(
                                popup.title,
                                style: app.fontStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.inkPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => app.dismissAdminPopup(true),
                          icon: Icon(
                            LucideIcons.x,
                            size: 18,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 340),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (safeImageUrl != null) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  safeImageUrl,
                                  height: 185,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            Text(
                              popup.message,
                              style: app.fontStyle(
                                fontSize: 14,
                                color: tokens.inkBody,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (safeActionUrl != null)
                          OutlinedButton.icon(
                            onPressed: () async {
                              final uri = Uri.tryParse(safeActionUrl);
                              if (uri != null) {
                                await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              }
                              await app.dismissAdminPopup(true);
                            },
                            icon: const Icon(
                              LucideIcons.externalLink,
                              size: 14,
                            ),
                            label: Text(
                              popup.actionLabel?.isNotEmpty == true
                                  ? popup.actionLabel!
                                  : 'Open Link',
                            ),
                          ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: btnColor,
                            foregroundColor: btnInk,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => app.dismissAdminPopup(true),
                          child: Text(
                            'Got It',
                            style: app.fontStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: btnInk,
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
