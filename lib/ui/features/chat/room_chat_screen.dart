import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/services/academic_service.dart';
import '../../../data/services/supabase_client_service.dart';
import '../../../domain/models/academic_models.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/network_status_dot.dart';
import '../../core/widgets/samay_avatar_widget.dart';

class RoomChatScreen extends StatefulWidget {
  const RoomChatScreen({super.key});

  @override
  State<RoomChatScreen> createState() => _RoomChatScreenState();
}

class _RoomChatScreenState extends State<RoomChatScreen> {
  final _academic = AcademicService();
  final _composerCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  String? _activeRoomId;
  List<RoomMessage> _messages = const [];
  bool _loading = true;
  bool _schemaReady = true;
  bool _sending = false;
  RealtimeChannel? _channel;
  AppController? _appRef;

  @override
  void initState() {
    super.initState();
    Future.microtask(_initRoom);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _appRef = context.read<AppController>();
    _appRef?.setActiveRoomChat(true);
  }

  void _initRoom() {
    final app = context.read<AppController>();
    final initialRoom = app.profile.roomId ??
        (app.rooms.isNotEmpty ? app.rooms.first.id : null);
    if (initialRoom != null) {
      _selectRoom(initialRoom);
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _selectRoom(String roomId) async {
    if (_activeRoomId == roomId && _channel != null) return;
    _activeRoomId = roomId;
    await _loadMessages();
    _subscribeRoom(roomId);
  }

  Future<void> _loadMessages() async {
    final rid = _activeRoomId;
    if (rid == null) return;
    setState(() => _loading = true);
    try {
      final res = await _academic.fetchRoomMessages(rid);
      if (!mounted) return;
      setState(() {
        _messages = res.messages;
        _schemaReady = res.schemaReady;
        _loading = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _subscribeRoom(String roomId) {
    if (_channel != null) {
      SupabaseClientService.client.removeChannel(_channel!);
      _channel = null;
    }
    _channel = SupabaseClientService.client
        .channel('room-chat-$roomId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'room_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'room_id',
            value: roomId,
          ),
          callback: (_) => _loadMessages(),
        )
        .onBroadcast(
          event: 'room_reset',
          callback: (_) {
            if (mounted) {
              setState(() => _messages = const []);
            }
          },
        )
        .subscribe();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(AppController app) async {
    final rid = _activeRoomId;
    final uid = app.session?.user.id;
    final text = _composerCtrl.text.trim();
    if (rid == null || uid == null || text.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await _academic.sendRoomMessage(
        roomId: rid,
        senderId: uid,
        senderName: app.profile.fullName,
        senderRole: app.role,
        body: text,
      );
      _composerCtrl.clear();
      await _loadMessages();
    } catch (e) {
      app.showErrorPopup('Send Failed', extractErrorInfo(e).message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _confirmResetChat(AppController app) async {
    final rid = _activeRoomId;
    if (rid == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Room Chat?'),
        content: const Text(
          'This permanently deletes all messages in this room for everyone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: app.tokens.urgentStatus.text,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset Chat'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _academic.resetRoomMessages(rid);
      await _channel?.sendBroadcastMessage(
        event: 'room_reset',
        payload: {'room_id': rid},
      );
      if (mounted) {
        setState(() => _messages = const []);
      }
      app.showToast('Room chat cleared');
    } catch (e) {
      app.showErrorPopup('Reset Failed', extractErrorInfo(e).message);
    }
  }

  @override
  void dispose() {
    _appRef?.setActiveRoomChat(false);
    if (_channel != null) {
      SupabaseClientService.client.removeChannel(_channel!);
    }
    _composerCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final uid = app.session?.user.id ?? app.profile.id;
    final currentRoom = app.rooms
        .where((r) => r.id == _activeRoomId)
        .firstOrNull;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          SafeArea(
            child: Column(
              children: [
                // Top Bar
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: tokens.canvas,
                    border: Border(
                      bottom: BorderSide(color: tokens.surfaceBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 4),
                      const NetworkStatusDot(size: 8),
                      IconButton(
                        onPressed: () => context.canPop()
                            ? context.pop()
                            : context.go('/'),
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
                              currentRoom?.roomName ?? 'Room Chat',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: app.fontStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: tokens.inkPrimary,
                              ),
                            ),
                            Text(
                              '${currentRoom?.secretCode ?? 'ROOM'} • ${_messages.length} messages',
                              style: app.fontStyle(
                                fontSize: 11.5,
                                color: tokens.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (app.role == UserRole.admin)
                        IconButton(
                          onPressed: () => _confirmResetChat(app),
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 18,
                            color: tokens.urgentStatus.text,
                          ),
                        ),
                      IconButton(
                        onPressed: _loadMessages,
                        icon: Icon(
                          LucideIcons.refreshCw,
                          size: 18,
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (app.role == UserRole.admin && app.rooms.length > 1)
                  Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      border: Border(
                        bottom: BorderSide(color: tokens.surfaceBorder),
                      ),
                    ),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: app.rooms.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final r = app.rooms[idx];
                        final active = r.id == _activeRoomId;
                        return ChoiceChip(
                          label: Text(r.roomName),
                          selected: active,
                          onSelected: (_) => _selectRoom(r.id),
                        );
                      },
                    ),
                  ),
                if (!_schemaReady)
                  Container(
                    margin: const EdgeInsets.all(12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.dueSoonStatus.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: tokens.dueSoonStatus.border),
                    ),
                    child: Text(
                      'Run upgrade_v25.sql in Supabase SQL Editor to enable room_messages.',
                      style: app.fontStyle(
                        fontSize: 12.5,
                        color: tokens.dueSoonStatus.text,
                      ),
                    ),
                  ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _messages.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.messageCircle,
                                size: 36,
                                color: tokens.inkMuted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Start the conversation',
                                style: app.fontStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: tokens.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.all(14),
                          itemCount: _messages.length,
                          itemBuilder: (_, idx) {
                            final msg = _messages[idx];
                            final isSelf = msg.senderId == uid;
                            final canDelete =
                                isSelf ||
                                app.role == UserRole.admin ||
                                (app.role == UserRole.crFaculty &&
                                    app.profile.roomId == msg.roomId);
                            AvatarConfig? senderAvatar;
                            if (!isSelf) {
                              for (final m in app.roomMembers) {
                                if (m.id == msg.senderId) {
                                  senderAvatar = m.avatar;
                                  break;
                                }
                              }
                              senderAvatar ??=
                                  AvatarConfig.demoForSeed(msg.senderId);
                            }

                            final bubble = Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              constraints: const BoxConstraints(maxWidth: 300),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isSelf
                                    ? tokens.accent
                                    : tokens.surface,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(14),
                                  topRight: const Radius.circular(14),
                                  bottomLeft: Radius.circular(
                                    isSelf ? 14 : 4,
                                  ),
                                  bottomRight: Radius.circular(
                                    isSelf ? 4 : 14,
                                  ),
                                ),
                                border: isSelf
                                    ? null
                                    : Border.all(color: tokens.surfaceBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (msg.senderRole == UserRole.admin)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            right: 4,
                                          ),
                                          child: Icon(
                                            LucideIcons.shieldCheck,
                                            size: 12,
                                            color: isSelf
                                                ? tokens.accentInk
                                                : tokens.accentText,
                                          ),
                                        )
                                      else if (msg.senderRole ==
                                          UserRole.crFaculty)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            right: 4,
                                          ),
                                          child: Icon(
                                            LucideIcons.crown,
                                            size: 12,
                                            color: isSelf
                                                ? tokens.accentInk
                                                : tokens.dueSoonStatus.text,
                                          ),
                                        ),
                                      Flexible(
                                        child: Text(
                                          msg.senderName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: app.fontStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: isSelf
                                                ? tokens.accentInk.withValues(
                                                    alpha: 0.85,
                                                  )
                                                : tokens.inkSecondary,
                                          ),
                                        ),
                                      ),
                                      if (canDelete) ...[
                                        const SizedBox(width: 6),
                                        GestureDetector(
                                          onTap: () async {
                                            await _academic.deleteRoomMessage(
                                              msg.id,
                                            );
                                            await _loadMessages();
                                          },
                                          child: Icon(
                                            LucideIcons.trash2,
                                            size: 12,
                                            color: isSelf
                                                ? tokens.accentInk.withValues(
                                                    alpha: 0.75,
                                                  )
                                                : tokens.urgentStatus.text,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    msg.body,
                                    style: app.fontStyle(
                                      fontSize: 13.5,
                                      color: isSelf
                                          ? tokens.accentInk
                                          : tokens.inkPrimary,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            );

                            if (isSelf) {
                              return Align(
                                alignment: Alignment.centerRight,
                                child: bubble,
                              );
                            }

                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(
                                    right: 8,
                                    bottom: 10,
                                  ),
                                  child: SamayAvatarWidget(
                                    config: senderAvatar!,
                                    size: 30,
                                    isCircle: true,
                                    borderColor: tokens.surfaceBorder,
                                    onTap: msg.senderId.isNotEmpty
                                        ? () =>
                                              context.push('/dm/${msg.senderId}')
                                        : null,
                                  ),
                                ),
                                Flexible(child: bubble),
                              ],
                            );
                          },
                        ),
                ),
                // Composer
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    border: Border(
                      top: BorderSide(color: tokens.surfaceBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _composerCtrl,
                          minLines: 1,
                          maxLines: 4,
                          onSubmitted: (_) => _sendMessage(app),
                          decoration: InputDecoration(
                            hintText: 'Message your room...',
                            filled: true,
                            fillColor: tokens.inputFill,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: tokens.surfaceBorder,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: tokens.accent,
                          foregroundColor: tokens.accentInk,
                        ),
                        onPressed: _sending ? null : () => _sendMessage(app),
                        icon: const Icon(LucideIcons.send, size: 17),
                      ),
                    ],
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
