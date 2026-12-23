import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../data/services/academic_service.dart';
import '../../../data/services/supabase_client_service.dart';
import '../../../domain/models/academic_models.dart';
import '../../../utils/time_utils.dart';
import '../../core/state/app_controller.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/samay_avatar_widget.dart';

class DirectChatScreen extends StatefulWidget {
  const DirectChatScreen({super.key, required this.peerId});

  final String peerId;

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  final _academic = AcademicService();
  final _composerCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  DmConversation? _conversation;
  List<DmMessage> _messages = const [];
  DmMessage? _replyTarget;

  bool _loading = true;
  bool _schemaReady = true;
  String? _initError;
  bool _peerTyping = false;

  RealtimeChannel? _msgChannel;
  RealtimeChannel? _typingChannel;
  Timer? _peerTypingExpiry;
  DateTime _lastTypingBroadcast = DateTime.fromMillisecondsSinceEpoch(0);
  AppController? _appRef;

  @override
  void initState() {
    super.initState();
    Future.microtask(_initChat);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _appRef = context.read<AppController>();
  }

  @override
  void dispose() {
    _appRef?.setActiveDmConversation(null);
    _peerTypingExpiry?.cancel();
    _teardownChannels();
    _composerCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _teardownChannels() {
    if (_msgChannel == null && _typingChannel == null) return;
    final client = SupabaseClientService.client;
    if (_msgChannel != null) {
      client.removeChannel(_msgChannel!);
      _msgChannel = null;
    }
    if (_typingChannel != null) {
      client.removeChannel(_typingChannel!);
      _typingChannel = null;
    }
  }

  Future<void> _initChat() async {
    final app = context.read<AppController>();
    final myUid = app.session?.user.id ?? app.profile.id;
    if (widget.peerId.trim().isEmpty || widget.peerId == myUid) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _initError = 'Choose another member to start a direct chat.';
      });
      return;
    }

    try {
      final conv = await app.openOrStartDm(widget.peerId);
      if (!mounted) return;
      _conversation = conv;
      app.setActiveDmConversation(conv.id);

      final res = await _academic.fetchDmMessages(conv.id);
      if (!mounted) return;
      setState(() {
        _messages = res.messages;
        _schemaReady = res.schemaReady;
        _loading = false;
        _initError = null;
      });
      _subscribeChannels(conv.id, myUid);
      unawaited(app.markDmRead(conv.id));
      _scrollToBottom();
    } catch (err) {
      if (!mounted) return;
      final missing = isSchemaMissingError(err);
      setState(() {
        _loading = false;
        _schemaReady = !missing;
        _initError = missing
            ? null
            : extractErrorInfo(err).message;
      });
    }
  }

  void _subscribeChannels(String conversationId, String myUid) {
    _teardownChannels();
    final client = SupabaseClientService.client;

    _msgChannel = client
        .channel('dm-messages-$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'dm_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            if (!mounted) return;
            final record = payload.newRecord;
            if (record.isEmpty) return;
            final incoming = DmMessage.fromJson(
              Map<String, dynamic>.from(record),
            );
            setState(() {
              // Deduplicate against confirmed rows or existing identical ids
              final idx = _messages.indexWhere((m) => m.id == incoming.id);
              if (idx >= 0) {
                final copy = List<DmMessage>.from(_messages);
                copy[idx] = incoming;
                _messages = copy;
              } else {
                _messages = [..._messages, incoming];
              }
            });
            if (incoming.senderId != myUid) {
              setState(() => _peerTyping = false);
              _peerTypingExpiry?.cancel();
              unawaited(
                context.read<AppController>().markDmRead(conversationId),
              );
            }
            _scrollToBottom();
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'dm_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            if (!mounted) return;
            final record = payload.newRecord;
            if (record.isEmpty) return;
            final updated = DmMessage.fromJson(
              Map<String, dynamic>.from(record),
            );
            setState(() {
              _messages = _messages
                  .map((m) => m.id == updated.id ? updated : m)
                  .toList();
            });
          },
        )
        .subscribe();

    _typingChannel = client
        .channel('dm-typing-$conversationId')
        .onBroadcast(
          event: 'typing',
          callback: (payload) {
            if (!mounted) return;
            final sender = payload['senderId']?.toString() ?? '';
            if (sender == myUid || sender.isEmpty) return;
            setState(() => _peerTyping = true);
            _peerTypingExpiry?.cancel();
            _peerTypingExpiry = Timer(const Duration(seconds: 3), () {
              if (!mounted) return;
              setState(() => _peerTyping = false);
            });
          },
        )
        .subscribe();
  }

  void _emitTyping() {
    final channel = _typingChannel;
    final conv = _conversation;
    if (channel == null || conv == null) return;
    final now = DateTime.now();
    if (now.difference(_lastTypingBroadcast).inMilliseconds < 1200) return;
    _lastTypingBroadcast = now;
    final uid = context.read<AppController>().session?.user.id ?? '';
    if (uid.isEmpty) return;
    unawaited(
      channel.sendBroadcastMessage(
        event: 'typing',
        payload: {'senderId': uid},
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendMessage([DmMessage? retryTarget]) async {
    final app = context.read<AppController>();
    final uid = app.session?.user.id;
    final conv = _conversation;
    if (uid == null || conv == null) return;

    final rawText = retryTarget != null ? retryTarget.body : _composerCtrl.text;
    final text = rawText.trim();
    if (text.isEmpty) return;

    final replyId = retryTarget != null
        ? retryTarget.replyToId
        : _replyTarget?.id;
    final replyPrev = retryTarget != null
        ? retryTarget.replyPreview
        : _replyTarget?.body;

    final localId =
        retryTarget?.id ?? 'local-${DateTime.now().microsecondsSinceEpoch}';
    final optimistic = DmMessage(
      id: localId,
      conversationId: conv.id,
      senderId: uid,
      body: text,
      replyToId: replyId,
      replyPreview: replyPrev,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      sendStatus: DmSendStatus.sending,
    );

    if (retryTarget == null) {
      _composerCtrl.clear();
      _replyTarget = null;
    }

    setState(() {
      if (retryTarget != null) {
        _messages = _messages
            .map((m) => m.id == retryTarget.id ? optimistic : m)
            .toList();
      } else {
        _messages = [..._messages, optimistic];
      }
    });
    _scrollToBottom();

    try {
      final saved = await _academic.sendDmMessage(
        conversationId: conv.id,
        senderId: uid,
        body: text,
        replyToId: replyId,
        replyPreview: replyPrev,
      );
      if (!mounted) return;
      setState(() {
        // Remove local optimistic placeholder & deduplicate against realtime insert
        final withoutLocal = _messages.where((m) => m.id != localId).toList();
        final existingIdx = withoutLocal.indexWhere((m) => m.id == saved.id);
        if (existingIdx >= 0) {
          withoutLocal[existingIdx] = saved;
          _messages = withoutLocal;
        } else {
          _messages = [...withoutLocal, saved];
        }
      });
      unawaited(app.refreshDmConversations());
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _messages = _messages
            .map(
              (m) => m.id == localId
                  ? m.copyWith(sendStatus: DmSendStatus.failed)
                  : m,
            )
            .toList();
      });
      app.showToast(extractErrorInfo(err).message, isSuccess: false);
    }
  }

  Future<void> _showMessageActions(DmMessage msg, bool isSelf) async {
    if (msg.isDeleted) return;
    final app = context.read<AppController>();
    final tokens = app.tokens;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(LucideIcons.reply, color: tokens.inkPrimary),
                title: Text('Reply', style: app.fontStyle(fontSize: 14.5)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _replyTarget = msg);
                },
              ),
              ListTile(
                leading: Icon(LucideIcons.copy, color: tokens.inkPrimary),
                title: Text('Copy text', style: app.fontStyle(fontSize: 14.5)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Clipboard.setData(ClipboardData(text: msg.body));
                  if (!mounted) return;
                  app.showToast('Copied to clipboard');
                },
              ),
              if (isSelf && msg.sendStatus == DmSendStatus.sent)
                ListTile(
                  leading: Icon(
                    LucideIcons.trash2,
                    color: tokens.urgentStatus.text,
                  ),
                  title: Text(
                    'Delete for everyone',
                    style: app.fontStyle(
                      fontSize: 14.5,
                      color: tokens.urgentStatus.text,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      await _academic.softDeleteDmMessage(msg.id);
                      if (!mounted) return;
                      setState(() {
                        _messages = _messages
                            .map(
                              (m) => m.id == msg.id
                                  ? m.copyWith(
                                      isDeleted: true,
                                      body: 'Message deleted',
                                    )
                                  : m,
                            )
                            .toList();
                      });
                      unawaited(app.refreshDmConversations());
                    } catch (err) {
                      if (!mounted) return;
                      app.showToast(
                        extractErrorInfo(err).message,
                        isSuccess: false,
                      );
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  RoomMember? _resolvePeer(AppController app) {
    for (final m in app.roomMembers) {
      if (m.id == widget.peerId) return m;
    }
    return null;
  }

  String _dateLabel(int ms) {
    if (ms <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(msgDay).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('d MMM yyyy').format(dt);
  }

  String _timeLabel(int ms) {
    if (ms <= 0) return '';
    return DateFormat('h:mm a').format(
      DateTime.fromMillisecondsSinceEpoch(ms).toLocal(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final uid = app.session?.user.id ?? app.profile.id;
    final peer = _resolvePeer(app);
    final peerName = peer?.fullName ?? 'Member';
    final isOnline = app.onlineMemberIds.contains(widget.peerId);
    final lastSeenIso =
        app.memberLastSeenMap[widget.peerId] ?? peer?.lastSeenAt;
    final lastSeenMs = lastSeenIso != null
        ? DateTime.tryParse(lastSeenIso)?.millisecondsSinceEpoch
        : null;

    final liveConv =
        app.dmConversationForPeer(widget.peerId) ?? _conversation;

    final statusSubtitle = _peerTyping
        ? 'typing...'
        : (isOnline
              ? 'Online now'
              : (lastSeenMs != null
                    ? 'Last seen ${formatRelativeTime(lastSeenMs)}'
                    : (peer?.rollNumber ?? 'Class member')));

    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.76;

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          SafeArea(
            child: Column(
              children: [
                // WhatsApp-style Peer Header
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    border: Border(
                      bottom: BorderSide(color: tokens.surfaceBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => context.pop(),
                        icon: Icon(
                          LucideIcons.arrowLeft,
                          color: tokens.inkPrimary,
                        ),
                      ),
                      SamayAvatarWidget(
                        config:
                            peer?.avatar ??
                            AvatarConfig.demoForSeed(widget.peerId),
                        size: 40,
                        isCircle: true,
                        borderColor: tokens.surfaceBorder,
                        showOnlineDot: true,
                        isOnline: isOnline,
                        onlineDotBgColor: tokens.surface,
                        onlineDotActiveColor: tokens.completedStatus.text,
                        onlineDotInactiveColor: tokens.inkMuted,
                        onTap: () => showSamayAvatarInspectDialog(
                          context,
                          displayName: peerName,
                          config:
                              peer?.avatar ??
                              AvatarConfig.demoForSeed(widget.peerId),
                          subtitle: statusSubtitle,
                          surfaceColor: tokens.surface,
                          borderColor: tokens.surfaceBorder,
                          inkPrimary: tokens.inkPrimary,
                          inkSecondary: tokens.inkSecondary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    peerName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: app.fontStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.inkPrimary,
                                    ),
                                  ),
                                ),
                                if (peer != null &&
                                    peer.role != UserRole.student) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tokens.accentSoft,
                                      borderRadius: BorderRadius.circular(9999),
                                    ),
                                    child: Text(
                                      peer.role.displayLabel,
                                      style: app.fontStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: tokens.accentText,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              statusSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: app.fontStyle(
                                fontSize: 11.5,
                                fontWeight: _peerTyping
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _peerTyping
                                    ? tokens.accentText
                                    : (isOnline
                                          ? tokens.completedStatus.text
                                          : tokens.inkMuted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (!_schemaReady)
                  Container(
                    margin: const EdgeInsets.all(12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: tokens.dueSoonStatus.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tokens.dueSoonStatus.border),
                    ),
                    child: Text(
                      'Run upgrade_v26_avatars_and_dms.sql in Supabase SQL Editor to enable personal DMs.',
                      style: app.fontStyle(
                        fontSize: 12.5,
                        color: tokens.dueSoonStatus.text,
                      ),
                    ),
                  ),

                // Message Thread
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _initError != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.triangleAlert,
                                  size: 32,
                                  color: tokens.urgentStatus.text,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _initError!,
                                  textAlign: TextAlign.center,
                                  style: app.fontStyle(
                                    fontSize: 13.5,
                                    color: tokens.inkSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _messages.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SamayAvatarWidget(
                                  config:
                                      peer?.avatar ??
                                      AvatarConfig.demoForSeed(widget.peerId),
                                  size: 72,
                                  isCircle: true,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Say hello to $peerName',
                                  style: app.fontStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: tokens.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Your personal 1-on-1 messages are private between you two.',
                                  textAlign: TextAlign.center,
                                  style: app.fontStyle(
                                    fontSize: 12.5,
                                    color: tokens.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                          itemCount: _messages.length,
                          itemBuilder: (context, index) {
                            final msg = _messages[index];
                            final isSelf = msg.senderId == uid;
                            final prev = index > 0 ? _messages[index - 1] : null;
                            final next = index + 1 < _messages.length
                                ? _messages[index + 1]
                                : null;

                            final dateText = _dateLabel(msg.createdAtMs);
                            final prevDateText = prev != null
                                ? _dateLabel(prev.createdAtMs)
                                : '';
                            final showDateChip =
                                dateText.isNotEmpty &&
                                dateText != prevDateText;

                            final groupedWithNext =
                                next != null && next.senderId == msg.senderId;
                            final readByPeer =
                                msg.isReadByPeer(liveConv, uid);

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (showDateChip)
                                  Center(
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tokens.surfaceElevated,
                                        borderRadius: BorderRadius.circular(
                                          9999,
                                        ),
                                      ),
                                      child: Text(
                                        dateText,
                                        style: app.fontStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: tokens.inkSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                Align(
                                  alignment: isSelf
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: GestureDetector(
                                    onLongPress: () =>
                                        _showMessageActions(msg, isSelf),
                                    onTap: msg.sendStatus == DmSendStatus.failed
                                        ? () => _sendMessage(msg)
                                        : null,
                                    child: Container(
                                      margin: EdgeInsets.only(
                                        bottom: groupedWithNext ? 4 : 10,
                                      ),
                                      constraints: BoxConstraints(
                                        maxWidth: maxBubbleWidth.clamp(
                                          220,
                                          340,
                                        ),
                                      ),
                                      padding: const EdgeInsets.fromLTRB(
                                        13,
                                        9,
                                        12,
                                        8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: msg.isDeleted
                                            ? tokens.surfaceElevated
                                            : (isSelf
                                                  ? tokens.accent
                                                  : tokens.surface),
                                        borderRadius: BorderRadius.only(
                                          topLeft: const Radius.circular(16),
                                          topRight: const Radius.circular(16),
                                          bottomLeft: Radius.circular(
                                            isSelf ? 16 : 4,
                                          ),
                                          bottomRight: Radius.circular(
                                            isSelf ? 4 : 16,
                                          ),
                                        ),
                                        border: (isSelf && !msg.isDeleted)
                                            ? null
                                            : Border.all(
                                                color: tokens.surfaceBorder,
                                              ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (!msg.isDeleted &&
                                              msg.replyPreview != null &&
                                              msg.replyPreview!.isNotEmpty)
                                            Container(
                                              margin: const EdgeInsets.only(
                                                bottom: 6,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: isSelf
                                                    ? Colors.black.withValues(
                                                        alpha: 0.14,
                                                      )
                                                    : tokens.surfaceElevated,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border(
                                                  left: BorderSide(
                                                    color: isSelf
                                                        ? tokens.accentInk
                                                        : tokens.accent,
                                                    width: 3,
                                                  ),
                                                ),
                                              ),
                                              child: Text(
                                                msg.replyPreview!,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: app.fontStyle(
                                                  fontSize: 11.5,
                                                  color: isSelf
                                                      ? tokens.accentInk
                                                            .withValues(
                                                              alpha: 0.85,
                                                            )
                                                      : tokens.inkSecondary,
                                                ),
                                              ),
                                            ),
                                          Text(
                                            msg.isDeleted
                                                ? 'This message was deleted'
                                                : msg.body,
                                            style: app.fontStyle(
                                              fontSize: 13.8,
                                              height: 1.35,
                                              color: msg.isDeleted
                                                  ? tokens.inkMuted
                                                  : (isSelf
                                                        ? tokens.accentInk
                                                        : tokens.inkPrimary),
                                            ).copyWith(
                                              fontStyle: msg.isDeleted
                                                  ? FontStyle.italic
                                                  : FontStyle.normal,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                _timeLabel(msg.createdAtMs),
                                                style: app.fontStyle(
                                                  fontSize: 10,
                                                  color: msg.isDeleted
                                                      ? tokens.inkMuted
                                                      : (isSelf
                                                            ? tokens.accentInk
                                                                  .withValues(
                                                                    alpha: 0.72,
                                                                  )
                                                            : tokens.inkMuted),
                                                ),
                                              ),
                                              if (isSelf) ...[
                                                const SizedBox(width: 4),
                                                if (msg.sendStatus ==
                                                    DmSendStatus.sending)
                                                  Icon(
                                                    LucideIcons.clock,
                                                    size: 11,
                                                    color: tokens.accentInk
                                                        .withValues(alpha: 0.7),
                                                  )
                                                else if (msg.sendStatus ==
                                                    DmSendStatus.failed)
                                                  Icon(
                                                    LucideIcons.rotateCcw,
                                                    size: 12,
                                                    color: tokens
                                                        .urgentStatus
                                                        .text,
                                                  )
                                                else
                                                  Icon(
                                                    readByPeer
                                                        ? LucideIcons.checkCheck
                                                        : LucideIcons.check,
                                                    size: 13,
                                                    color: msg.isDeleted
                                                        ? tokens.inkMuted
                                                        : (readByPeer
                                                              ? tokens.accentInk
                                                              : tokens.accentInk
                                                                    .withValues(
                                                                      alpha:
                                                                          0.65,
                                                                    )),
                                                  ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),

                // Reply Banner if active
                if (_replyTarget != null)
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: tokens.surfaceElevated,
                      border: Border(
                        top: BorderSide(color: tokens.surfaceBorder),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 3,
                          height: 30,
                          decoration: BoxDecoration(
                            color: tokens.accent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _replyTarget!.senderId == uid
                                    ? 'Replying to yourself'
                                    : 'Replying to $peerName',
                                style: app.fontStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.accentText,
                                ),
                              ),
                              Text(
                                _replyTarget!.body,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: app.fontStyle(
                                  fontSize: 12,
                                  color: tokens.inkSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => setState(() => _replyTarget = null),
                          icon: Icon(
                            LucideIcons.x,
                            size: 16,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Message Composer
                if (_initError == null)
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    decoration: BoxDecoration(
                      color: tokens.surface,
                      border: Border(
                        top: BorderSide(color: tokens.surfaceBorder),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _composerCtrl,
                            enabled: _schemaReady && !_loading,
                            minLines: 1,
                            maxLines: 5,
                            onChanged: (_) => _emitTyping(),
                            onSubmitted: (_) => _sendMessage(),
                            decoration: InputDecoration(
                              hintText: 'Message $peerName...',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 46,
                          width: 46,
                          child: FilledButton(
                            onPressed: _schemaReady && !_loading
                                ? () => _sendMessage()
                                : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: tokens.accent,
                              foregroundColor: tokens.accentInk,
                              padding: EdgeInsets.zero,
                              shape: const CircleBorder(),
                            ),
                            child: const Icon(LucideIcons.send, size: 17),
                          ),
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
