import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/academic_models.dart';
import '../../../utils/time_utils.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/app_header.dart';
import '../../core/widgets/samay_avatar_widget.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  String _roleFilter = 'all'; // 'all' | 'online' | 'cr' | 'students'
  String _localQuery = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int _roleRank(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return 0;
      case UserRole.crFaculty:
        return 1;
      case UserRole.student:
        return 2;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final selfId = app.session?.user.id ?? app.profile.id;
    final members = app.roomMembers;

    final crCount = members
        .where((m) => m.role == UserRole.crFaculty)
        .length;
    final studentCount = members
        .where((m) => m.role == UserRole.student)
        .length;
    final adminCount = members.where((m) => m.role == UserRole.admin).length;
    final onlineCount = members
        .where((m) => app.onlineMemberIds.contains(m.id))
        .length;

    final combinedQuery = (_localQuery.trim().isNotEmpty
            ? _localQuery
            : app.searchQuery)
        .trim()
        .toLowerCase();

    final filtered = members.where((m) {
      final isOnline = app.onlineMemberIds.contains(m.id);
      if (_roleFilter == 'online' && !isOnline) return false;
      if (_roleFilter == 'cr' && m.role != UserRole.crFaculty) return false;
      if (_roleFilter == 'students' && m.role != UserRole.student) return false;

      if (combinedQuery.isNotEmpty) {
        final hay =
            '${m.fullName} ${m.rollNumber} ${m.roomName ?? ''}'.toLowerCase();
        if (!hay.contains(combinedQuery)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final rCmp = _roleRank(a.role).compareTo(_roleRank(b.role));
        if (rCmp != 0) return rCmp;
        final aOnline = app.onlineMemberIds.contains(a.id) ? 0 : 1;
        final bOnline = app.onlineMemberIds.contains(b.id) ? 0 : 1;
        if (aOnline != bOnline) return aOnline - bOnline;
        return a.fullName.compareTo(b.fullName);
      });

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppHeader(
            title: 'Members',
            subtitle: '${members.length} members • $onlineCount online',
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: app.refreshRoomMembers,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 114),
                children: [
                  // Classroom Summary Card (matching Image 1 & 2 clean card styling)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: tokens.surfaceBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: tokens.surfaceElevated,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                LucideIcons.users,
                                size: 20,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    app.profile.roomName ?? 'Classroom Roster',
                                    style: app.fontStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.inkPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    app.profile.semesterBadge.toUpperCase(),
                                    style: app.fontStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.inkMuted,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (app.profile.roomCode != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.surfaceElevated,
                                  borderRadius: BorderRadius.circular(9999),
                                ),
                                child: Text(
                                  app.profile.roomCode!,
                                  style: app.fontStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.inkPrimary,
                                    mono: true,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _StatChip('Online: $onlineCount', app),
                            _StatChip('Total: ${members.length}', app),
                            _StatChip('CR: $crCount', app),
                            _StatChip('Students: $studentCount', app),
                            if (adminCount > 0)
                              _StatChip('Admin: $adminCount', app),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: tokens.accent,
                                  foregroundColor: tokens.accentInk,
                                  minimumSize: const Size.fromHeight(50),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: () => context.push('/room-chat'),
                                icon: const Icon(
                                  LucideIcons.users,
                                  size: 15,
                                ),
                                label: Text(
                                  'Room Chat',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: app.fontStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.accentInk,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: app.dmUnreadCount > 0
                                      ? tokens.accentSoft
                                      : tokens.surfaceElevated,
                                  foregroundColor: tokens.inkPrimary,
                                  side: BorderSide(
                                    color: app.dmUnreadCount > 0
                                        ? tokens.accentBorder
                                        : tokens.surfaceBorder,
                                  ),
                                  minimumSize: const Size.fromHeight(50),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: () => context.push('/messages'),
                                icon: Icon(
                                  LucideIcons.messageCircle,
                                  size: 15,
                                  color: app.dmUnreadCount > 0
                                      ? tokens.accentText
                                      : tokens.inkPrimary,
                                ),
                                label: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Direct Chats',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: app.fontStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: app.dmUnreadCount > 0
                                              ? tokens.accentText
                                              : tokens.inkPrimary,
                                        ),
                                      ),
                                    ),
                                    if (app.dmUnreadCount > 0) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tokens.accent,
                                          borderRadius: BorderRadius.circular(
                                            9999,
                                          ),
                                        ),
                                        child: Text(
                                          '${app.dmUnreadCount}',
                                          style: app.fontStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: tokens.accentInk,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (app.role != UserRole.admin &&
                      app.roomMembersUnavailable) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: tokens.dueSoonStatus.bg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: tokens.dueSoonStatus.border),
                      ),
                      child: Text(
                        'Room roster requires get_room_members RPC in Supabase.',
                        style: app.fontStyle(
                          fontSize: 12,
                          color: tokens.dueSoonStatus.text,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _localQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Search members by name, roll, or room...',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 16,
                        color: tokens.inkMuted,
                      ),
                      filled: true,
                      fillColor: tokens.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9999),
                        borderSide: BorderSide(color: tokens.surfaceBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9999),
                        borderSide: BorderSide(color: tokens.surfaceBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9999),
                        borderSide: BorderSide(
                          color: tokens.inkPrimary,
                          width: 1.2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _FilterPillChip(
                        label: 'All',
                        selected: _roleFilter == 'all',
                        onTap: () => setState(() => _roleFilter = 'all'),
                        app: app,
                      ),
                      _FilterPillChip(
                        label: 'Online',
                        selected: _roleFilter == 'online',
                        onTap: () => setState(() => _roleFilter = 'online'),
                        app: app,
                      ),
                      _FilterPillChip(
                        label: 'CR',
                        selected: _roleFilter == 'cr',
                        onTap: () => setState(() => _roleFilter = 'cr'),
                        app: app,
                      ),
                      _FilterPillChip(
                        label: 'Students',
                        selected: _roleFilter == 'students',
                        onTap: () => setState(() => _roleFilter = 'students'),
                        app: app,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (filtered.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: tokens.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: tokens.surfaceBorder),
                      ),
                      child: Column(
                        children: [
                          Text(
                            app.profile.roomId == null
                                ? 'No room assigned'
                                : 'No matching members',
                            style: app.fontStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: tokens.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {
                                _roleFilter = 'all';
                                _localQuery = '';
                              });
                            },
                            child: const Text('Reset filters'),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filtered.map((m) {
                      final isSelf = m.id == selfId;
                      final isOnline = app.onlineMemberIds.contains(m.id);
                      final lastSeenIso =
                          app.memberLastSeenMap[m.id] ?? m.lastSeenAt;
                      final lastSeenMs = lastSeenIso != null
                          ? DateTime.tryParse(lastSeenIso)
                                ?.millisecondsSinceEpoch
                          : null;
                      final presenceLabel = isOnline
                          ? 'Online'
                          : (lastSeenMs != null
                                ? 'Last seen ${formatRelativeTime(lastSeenMs)}'
                                : 'Offline');
                      final hasUnreadDm =
                          !isSelf && app.hasUnreadDmFromPeer(m.id);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: isSelf
                              ? () => context.push('/avatar-editor')
                              : () => context.push('/dm/${m.id}'),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: hasUnreadDm
                                  ? tokens.accentSoft
                                  : tokens.surface,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: isSelf
                                    ? tokens.inkPrimary
                                    : (hasUnreadDm
                                          ? tokens.accentBorder
                                          : tokens.surfaceBorder),
                              ),
                            ),
                            child: Row(
                              children: [
                                SamayAvatarWidget(
                                  config: isSelf ? app.profile.avatar : m.avatar,
                                  size: 46,
                                  borderRadius: 15,
                                  borderColor: isSelf
                                      ? tokens.accentBorder
                                      : tokens.surfaceBorder,
                                  showOnlineDot: true,
                                  isOnline: isOnline,
                                  onlineDotBgColor: tokens.surface,
                                  onlineDotActiveColor: tokens.completedStatus.text,
                                  onlineDotInactiveColor: tokens.inkMuted,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              m.fullName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: app.fontStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                                color: tokens.inkPrimary,
                                              ),
                                            ),
                                          ),
                                          if (isSelf) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: tokens.surfaceElevated,
                                                borderRadius:
                                                    BorderRadius.circular(9999),
                                              ),
                                              child: Text(
                                                'You',
                                                style: app.fontStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: tokens.inkPrimary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${m.rollNumber} • $presenceLabel',
                                        style: app.fontStyle(
                                          fontSize: 11.5,
                                          color: isOnline
                                              ? tokens.completedStatus.text
                                              : tokens.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: m.role == UserRole.admin
                                        ? tokens.accent
                                        : tokens.surfaceElevated,
                                    borderRadius: BorderRadius.circular(9999),
                                  ),
                                  child: Text(
                                    m.role.displayLabel,
                                    style: app.fontStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: m.role == UserRole.admin
                                          ? tokens.accentInk
                                          : tokens.inkSecondary,
                                    ),
                                  ),
                                ),
                                if (!isSelf) ...[
                                  const SizedBox(width: 8),
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          color: hasUnreadDm
                                              ? tokens.accent
                                              : tokens.accentSoft,
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          LucideIcons.messageCircle,
                                          size: 16,
                                          color: hasUnreadDm
                                              ? tokens.accentInk
                                              : tokens.accentText,
                                        ),
                                      ),
                                      if (hasUnreadDm)
                                        Positioned(
                                          right: -1,
                                          top: -1,
                                          child: Container(
                                            width: 9,
                                            height: 9,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: tokens.urgentStatus.text,
                                              border: Border.all(
                                                color: tokens.surface,
                                                width: 1.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPillChip extends StatelessWidget {
  const _FilterPillChip({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.app,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? tokens.accent : tokens.chipFill,
          borderRadius: BorderRadius.circular(9999),
          border: Border.all(
            color: selected ? tokens.accent : tokens.chipBorder,
          ),
        ),
        child: Text(
          label,
          style: app.fontStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? tokens.accentInk : tokens.inkBody,
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip(this.text, this.app);
  final String text;
  final AppController app;

  @override
  Widget build(BuildContext context) {
    final tokens = app.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tokens.surfaceElevated,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Text(
        text,
        style: app.fontStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: tokens.inkSecondary,
          tabularNums: true,
        ),
      ),
    );
  }
}
