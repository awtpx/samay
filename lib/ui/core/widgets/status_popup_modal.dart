import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../theme/app_tokens.dart';
import 'motion_primitives.dart';

class StatusPopupModal extends StatelessWidget {
  const StatusPopupModal({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final popup = app.activePopup;
    if (popup == null) return const SizedBox.shrink();

    final tokens = app.tokens;
    final palette = popup.isSuccess
        ? tokens.completedStatus
        : tokens.urgentStatus;
    final btnInk = getContrastingTextColor(palette.text);

    return ColoredBox(
      color: const Color(0x940F172A),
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
                          child: Icon(
                            popup.isSuccess
                                ? LucideIcons.circleCheck
                                : LucideIcons.triangleAlert,
                            size: 18,
                            color: palette.text,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                popup.title,
                                style: app.fontStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.inkPrimary,
                                ),
                              ),
                              if (popup.code != null && popup.code!.isNotEmpty)
                                Text(
                                  popup.code!,
                                  style: app.fontStyle(
                                    fontSize: 11,
                                    color: tokens.inkMuted,
                                    mono: true,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => app.dismissPopup(false),
                          icon: Icon(
                            LucideIcons.x,
                            size: 18,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: palette.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.border),
                      ),
                      child: SelectableText(
                        popup.message,
                        style: app.fontStyle(
                          fontSize: 13.5,
                          color: tokens.inkBody,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (app.popupQueueCount > 1)
                          TextButton(
                            onPressed: () => app.dismissPopup(true),
                            child: Text(
                              'Clear All (${app.popupQueueCount})',
                              style: app.fontStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: tokens.inkSecondary,
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.text,
                            foregroundColor: btnInk,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => app.dismissPopup(false),
                          child: Text(
                            app.popupQueueCount > 1 ? 'Next' : 'OK, Got It',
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
