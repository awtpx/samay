import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import 'motion_primitives.dart';

class ToastBanner extends StatelessWidget {
  const ToastBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final toast = app.activeToast;
    if (toast == null) return const SizedBox.shrink();

    final tokens = app.tokens;
    final palette = toast.isSuccess
        ? tokens.completedStatus
        : tokens.urgentStatus;
    final topPad = MediaQuery.viewPaddingOf(context).top;

    return Positioned(
      top: (topPad > 12 ? topPad : 12) + 64,
      left: 18,
      right: 18,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: MotionSlideEntrance(
            beginOffsetY: -18,
            duration: const Duration(milliseconds: 230),
            child: Material(
              color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: tokens.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(
                    toast.isSuccess
                        ? LucideIcons.circleCheck
                        : LucideIcons.triangleAlert,
                    size: 18,
                    color: palette.text,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      toast.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: app.fontStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: tokens.inkPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: app.dismissToast,
                    child: Icon(
                      LucideIcons.x,
                      size: 16,
                      color: tokens.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}
