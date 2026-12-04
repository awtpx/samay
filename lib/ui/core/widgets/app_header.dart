import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/academic_models.dart';
import '../state/app_controller.dart';
import 'motion_primitives.dart';
import 'network_status_dot.dart';

class AppHeader extends StatefulWidget {
  const AppHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  String _initialsFor(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .toList();
    if (parts.isEmpty) return 'S';
    return parts.map((p) => p[0].toUpperCase()).join();
  }

  String _timeGreeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'GOOD MORNING';
    if (h < 17) return 'GOOD AFTERNOON';
    return 'GOOD EVENING';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final canAdmin = app.canPublish;

    if (_searchCtrl.text != app.searchQuery) {
      _searchCtrl.text = app.searchQuery;
      _searchCtrl.selection = TextSelection.collapsed(
        offset: app.searchQuery.length,
      );
    }

    final eyebrow = widget.subtitle != null && widget.subtitle!.isNotEmpty
        ? widget.subtitle!.toUpperCase()
        : '${_timeGreeting()} • ${app.profile.semesterBadge.toUpperCase()}';

    final initials = _initialsFor(app.profile.fullName);

    return Container(
      color: tokens.canvas,
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Editorial Avatar / Monogram + Online Indicator (from reference UI #2)
              GestureDetector(
                onTap: canAdmin ? () => context.push('/admin') : null,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: tokens.surfaceBorder),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0A000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials,
                        style: app.fontStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: tokens.inkPrimary,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: tokens.canvas,
                          shape: BoxShape.circle,
                        ),
                        child: const NetworkStatusDot(size: 8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: app.fontStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkMuted,
                        letterSpacing: 1.25,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: app.fontStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: tokens.inkPrimary,
                        letterSpacing: -0.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (canAdmin) ...[
                InkWell(
                  onTap: () => context.push('/admin'),
                  borderRadius: BorderRadius.circular(9999),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: tokens.accent,
                      borderRadius: BorderRadius.circular(9999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          app.role == UserRole.admin
                              ? LucideIcons.shieldCheck
                              : LucideIcons.keyRound,
                          size: 13,
                          color: tokens.accentInk,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          app.role.displayLabel,
                          style: app.fontStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: tokens.accentInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              _HeaderCircleButton(
                icon: app.isSearchOpen ? LucideIcons.x : LucideIcons.search,
                active: app.isSearchOpen,
                onTap: () {
                  app.toggleSearch();
                  if (app.isSearchOpen) {
                    Future.microtask(() => _focusNode.requestFocus());
                  }
                },
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: samayMotionCurve,
            child: app.isSearchOpen
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: _focusNode.hasFocus
                              ? tokens.inkPrimary
                              : tokens.surfaceBorder,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.search,
                            size: 15,
                            color: tokens.inkMuted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              focusNode: _focusNode,
                              onChanged: app.setSearchQuery,
                              style: app.fontStyle(
                                fontSize: 13.5,
                                color: tokens.inkPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Search deadlines, assets, or members...',
                                hintStyle: app.fontStyle(
                                  fontSize: 13.5,
                                  color: tokens.inkMuted,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (app.searchQuery.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _searchCtrl.clear();
                                app.setSearchQuery('');
                              },
                              child: Icon(
                                LucideIcons.x,
                                size: 15,
                                color: tokens.inkMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tokens = context.watch<AppController>().tokens;
    return MotionPressable(
      pressedScale: 0.91,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: samayMotionCurve,
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: active ? tokens.accent : tokens.surface,
            shape: BoxShape.circle,
            border: Border.all(
              color: active ? tokens.accent : tokens.surfaceBorder,
            ),
          ),
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (child, anim) => RotationTransition(
              turns: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: Icon(
              icon,
              key: ValueKey(icon.codePoint),
              size: 16,
              color: active ? tokens.accentInk : tokens.inkPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
