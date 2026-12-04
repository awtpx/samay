import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/academic_models.dart';
import '../state/app_controller.dart';
import 'motion_primitives.dart';

class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.currentIndex,
    required this.onSelectTab,
  });

  final int currentIndex;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bottomOffset = bottomInset > 12 ? bottomInset : 14.0;

    final capsuleBg = tokens.tabBarBg;
    final activePillBg = tokens.accent;
    final activePillInk = tokens.accentInk;
    final inactiveIconColor = tokens.inkMuted;

    final hasPanelTab = app.canPublish;
    final isAdmin = app.role == UserRole.admin;

    final tabs = [
      (
        idx: 0,
        keyName: 'deadlines',
        label: 'Deadlines',
        icon: LucideIcons.calendarCheck2,
      ),
      (
        idx: 1,
        keyName: 'assets',
        label: 'Assets',
        icon: LucideIcons.folderOpen,
      ),
      (
        idx: 2,
        keyName: 'members',
        label: 'Members',
        icon: LucideIcons.users,
      ),
      (
        idx: 3,
        keyName: 'profile',
        label: 'Profile',
        icon: LucideIcons.user,
      ),
      if (hasPanelTab)
        (
          idx: 4,
          keyName: 'panel',
          label: isAdmin ? 'Admin' : 'CR',
          icon: isAdmin ? LucideIcons.shieldCheck : LucideIcons.keyRound,
        ),
    ];

    final children = <Widget>[];
    for (final t in tabs) {
      final selected = currentIndex == t.idx;
      children.add(
        MotionPressable(
          pressedScale: 0.94,
          child: GestureDetector(
            key: ValueKey('nav_tab_${t.keyName}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelectTab(t.idx),
            child: Semantics(
              button: true,
              selected: selected,
              label: t.label,
              child: Tooltip(
                message: t.label,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: samayMotionCurve,
                  height: 44,
                  padding: EdgeInsets.symmetric(
                    horizontal: selected
                        ? (hasPanelTab ? 12 : 15)
                        : (hasPanelTab ? 9 : 13),
                  ),
                  decoration: BoxDecoration(
                    color: selected ? activePillBg : Colors.transparent,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: samayMotionCurve,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          t.icon,
                          size: hasPanelTab ? 17 : 18,
                          color: selected ? activePillInk : inactiveIconColor,
                        ),
                        if (selected) ...[
                          SizedBox(width: hasPanelTab ? 5 : 7),
                          Text(
                            t.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: app.fontStyle(
                              fontSize: hasPanelTab ? 12 : 12.5,
                              fontWeight: FontWeight.w700,
                              color: activePillInk,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      if (t.idx == 1 && app.canPublish) {
        children.add(
          MotionPressable(
            pressedScale: 0.90,
            child: GestureDetector(
              key: const ValueKey('nav_quick_create'),
              onTap: () => app.openCreateSheet(
                currentIndex == 1 ? 'asset' : 'deadline',
              ),
              child: Tooltip(
                message: 'Publish new item',
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: tokens.chipFill,
                    shape: BoxShape.circle,
                    border: Border.all(color: tokens.surfaceBorder),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    LucideIcons.plus,
                    size: 18,
                    color: tokens.inkPrimary,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    return Positioned(
      left: 18,
      right: 18,
      bottom: bottomOffset,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9999),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9999),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: capsuleBg,
                    borderRadius: BorderRadius.circular(9999),
                    border: Border.all(color: tokens.tabBarBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: children,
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
