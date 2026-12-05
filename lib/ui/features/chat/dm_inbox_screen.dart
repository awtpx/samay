import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/academic_models.dart';
import '../../../utils/time_utils.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/samay_avatar_widget.dart';

class DmInboxScreen extends StatefulWidget {
  const DmInboxScreen({super.key});

  @override
  State<DmInboxScreen> createState() => _DmInboxScreenState();
}

class _DmInboxScreenState extends State<DmInboxScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<AppController>().refreshDmConversations();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  RoomMember? _findMember(List<RoomMember> members, String id) {
    for (final m in members) {
      if (m.id == id) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final uid = app.session?.user.id ?? app.profile.id;
    final q = _query.trim().toLowerCase();

    final existingPeerIds = <String>{};
    final visibleConvs = <({DmConversation conv, RoomMember? peer})>[];

    for (final conv in app.dmConversations) {
      final peerId = conv.peerIdFor(uid);
      if (peerId.isEmpty || peerId == uid) continue;
      existingPeerIds.add(peerId);
      final peer = _findMember(app.roomMembers, peerId);
      final name = (peer?.fullName ?? 'Member').toLowerCase();
      final roll = (peer?.rollNumber ?? '').toLowerCase();
      final lastMsg = conv.lastMessageText.toLowerCase();
      if (q.isEmpty ||
          name.contains(q) ||
          roll.contains(q) ||
          lastMsg.contains(q)) {
        visibleConvs.add((conv: conv, peer: peer));
      }
    }

    final otherMembers = app.roomMembers.where((m) {
      if (m.id == uid) return false;
      if (existingPeerIds.contains(m.id)) return false;
      if (q.isEmpty) return true;
      return m.fullName.toLowerCase().contains(q) ||
          m.rollNumber.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          SafeArea(
            child: Column(
              children: [
                // Top Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 16, 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => context.pop(),
                        icon: Icon(
                          LucideIcons.arrowLeft,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Direct Messages',
                              style: app.fontStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            Text(
                              app.dmUnreadCount > 0
                                  ? '${app.dmUnreadCount} unread chat${app.dmUnreadCount == 1 ? '' : 's'}'
                                  : 'Private 1-on-1 chats with members',
                              style: app.fontStyle(
                                fontSize: 11.5,
                                color: app.dmUnreadCount > 0
                                    ? tokens.accentText
                                    : tokens.inkMuted,
                                fontWeight: app.dmUnreadCount > 0
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh chats',
                        onPressed: () => app.refreshDmConversations(),
                        icon: Icon(
                          LucideIcons.refreshCw,
                          size: 18,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),

                // Search bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search chats or members...',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 16,
                        color: tokens.inkMuted,
                      ),
                      suffixIcon: q.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                              icon: Icon(
                                LucideIcons.x,
                                size: 15,
                                color: tokens.inkMuted,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),

                if (!app.dmSchemaReady)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.dueSoonStatus.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: tokens.dueSoonStatus.border),
                    ),
                    child: Text(
                      'Run upgrade_v26_avatars_and_dms.sql in Supabase SQL Editor to enable 1-on-1 personal DMs.',
                      style: app.fontStyle(
                        fontSize: 12.5,
                        color: tokens.dueSoonStatus.text,
                      ),
                    ),
                  ),

                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      await Future.wait([
                        app.refreshDmConversations(),
                        app.refreshRoomMembers(),
                      ]);
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      children: [
                        if (visibleConvs.isNotEmpty) ...[
                          _SectionLabel('Recent Chats', app, tokens),
                          const SizedBox(height: 8),
                          ...visibleConvs.map((entry) {
                            final conv = entry.conv;
                            final peer = entry.peer;
                            final peerId = conv.peerIdFor(uid);
                            final isOnline =
                                app.onlineMemberIds.contains(peerId);
                            final unread = conv.hasUnreadFor(uid);
                            final lastSenderSelf =
                                conv.lastMessageSenderId == uid;
                            final snippet = conv.lastMessageText.trim().isEmpty
                                ? 'Tap to say hello'
                                : (lastSenderSelf
                                      ? 'You: ${conv.lastMessageText}'
                                      : conv.lastMessageText);
                            final timeLabel = conv.lastMessageAtMs > 0
                                ? formatRelativeTime(conv.lastMessageAtMs)
                                : '';

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => context.push('/dm/$peerId'),
                                child: Container(
                                  padding: const EdgeInsets.all(13),
                                  decoration: BoxDecoration(
                                    color: unread
                                        ? tokens.accentSoft
                                        : tokens.surface,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: unread
                                          ? tokens.accentBorder
                                          : tokens.surfaceBorder,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      SamayAvatarWidget(
                                        config:
                                            peer?.avatar ??
                                            AvatarConfig.demoForSeed(peerId),
                                        size: 48,
                                        isCircle: true,
                                        borderColor: unread
                                            ? tokens.accent
                                            : tokens.surfaceBorder,
                                        showOnlineDot: true,
                                        isOnline: isOnline,
                                        onlineDotBgColor: tokens.surface,
                                        onlineDotActiveColor:
                                            tokens.completedStatus.text,
                                        onlineDotInactiveColor: tokens.inkMuted,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    peer?.fullName ??
                                                        'Class Member',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: app.fontStyle(
                                                      fontSize: 14.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: tokens.inkPrimary,
                                                    ),
                                                  ),
                                                ),
                                                if (peer != null &&
                                                    peer.role !=
                                                        UserRole.student) ...[
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          tokens.surfaceElevated,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            9999,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      peer.role.displayLabel,
                                                      style: app.fontStyle(
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            tokens.accentText,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              snippet,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: app.fontStyle(
                                                fontSize: 12.5,
                                                fontWeight: unread
                                                    ? FontWeight.w600
                                                    : FontWeight.w400,
                                                color: unread
                                                    ? tokens.inkPrimary
                                                    : tokens.inkSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          if (timeLabel.isNotEmpty)
                                            Text(
                                              timeLabel,
                                              style: app.fontStyle(
                                                fontSize: 11,
                                                fontWeight: unread
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: unread
                                                    ? tokens.accentText
                                                    : tokens.inkMuted,
                                              ),
                                            ),
                                          const SizedBox(height: 6),
                                          if (unread)
                                            Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: tokens.accent,
                                              ),
                                            )
                                          else
                                            Icon(
                                              LucideIcons.chevronRight,
                                              size: 15,
                                              color: tokens.inkMuted,
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                          const SizedBox(height: 14),
                        ],

                        if (otherMembers.isNotEmpty) ...[
                          _SectionLabel('Start a New Chat', app, tokens),
                          const SizedBox(height: 8),
                          ...otherMembers.map((m) {
                            final isOnline =
                                app.onlineMemberIds.contains(m.id);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: () => context.push('/dm/${m.id}'),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: tokens.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: tokens.surfaceBorder,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      SamayAvatarWidget(
                                        config: m.avatar,
                                        size: 42,
                                        isCircle: true,
                                        borderColor: tokens.surfaceBorder,
                                        showOnlineDot: true,
                                        isOnline: isOnline,
                                        onlineDotBgColor: tokens.surface,
                                        onlineDotActiveColor:
                                            tokens.completedStatus.text,
                                        onlineDotInactiveColor: tokens.inkMuted,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              m.fullName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: app.fontStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: tokens.inkPrimary,
                                              ),
                                            ),
                                            Text(
                                              '${m.rollNumber} • ${m.role.displayLabel}',
                                              style: app.fontStyle(
                                                fontSize: 11.5,
                                                color: tokens.inkSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tokens.accentSoft,
                                          borderRadius: BorderRadius.circular(
                                            9999,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              LucideIcons.send,
                                              size: 12,
                                              color: tokens.accentText,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Chat',
                                              style: app.fontStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: tokens.accentText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],

                        if (visibleConvs.isEmpty && otherMembers.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(
                                    LucideIcons.messagesSquare,
                                    size: 36,
                                    color: tokens.inkMuted,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'No matching conversations or members',
                                    style: app.fontStyle(
                                      fontSize: 13.5,
                                      color: tokens.inkSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, this.app, this.tokens);
  final String text;
  final AppController app;
  final AppThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: app.fontStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: tokens.inkMuted,
        letterSpacing: 0.9,
      ),
    );
  }
}
