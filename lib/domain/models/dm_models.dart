enum DmSendStatus { sending, sent, failed }

class DmConversation {
  const DmConversation({
    required this.id,
    required this.userLow,
    required this.userHigh,
    this.roomId,
    required this.lastMessageText,
    this.lastMessageSenderId,
    required this.lastMessageAt,
    required this.userLowLastReadAt,
    required this.userHighLastReadAt,
    required this.createdAt,
  });

  final String id;
  final String userLow;
  final String userHigh;
  final String? roomId;
  final String lastMessageText;
  final String? lastMessageSenderId;
  final String lastMessageAt;
  final String userLowLastReadAt;
  final String userHighLastReadAt;
  final String createdAt;

  String peerIdFor(String myId) => userLow == myId ? userHigh : userLow;

  int get lastMessageAtMs =>
      DateTime.tryParse(lastMessageAt)?.millisecondsSinceEpoch ?? 0;

  int myLastReadMs(String myId) {
    final iso = userLow == myId ? userLowLastReadAt : userHighLastReadAt;
    return DateTime.tryParse(iso)?.millisecondsSinceEpoch ?? 0;
  }

  int peerLastReadMs(String myId) {
    final iso = userLow == myId ? userHighLastReadAt : userLowLastReadAt;
    return DateTime.tryParse(iso)?.millisecondsSinceEpoch ?? 0;
  }

  bool hasUnreadFor(String myId) {
    if (myId.isEmpty) return false;
    if (lastMessageText.trim().isEmpty) return false;
    if (lastMessageSenderId == null || lastMessageSenderId == myId) {
      return false;
    }
    return lastMessageAtMs > myLastReadMs(myId);
  }

  DmConversation copyWith({
    String? lastMessageText,
    String? lastMessageSenderId,
    String? lastMessageAt,
    String? userLowLastReadAt,
    String? userHighLastReadAt,
  }) =>
      DmConversation(
        id: id,
        userLow: userLow,
        userHigh: userHigh,
        roomId: roomId,
        lastMessageText: lastMessageText ?? this.lastMessageText,
        lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
        lastMessageAt: lastMessageAt ?? this.lastMessageAt,
        userLowLastReadAt: userLowLastReadAt ?? this.userLowLastReadAt,
        userHighLastReadAt: userHighLastReadAt ?? this.userHighLastReadAt,
        createdAt: createdAt,
      );

  factory DmConversation.fromJson(Map<String, dynamic> json) => DmConversation(
        id: json['id']?.toString() ?? '',
        userLow:
            json['user_low']?.toString() ?? json['userLow']?.toString() ?? '',
        userHigh:
            json['user_high']?.toString() ?? json['userHigh']?.toString() ?? '',
        roomId: json['room_id']?.toString() ?? json['roomId']?.toString(),
        lastMessageText:
            json['last_message_text']?.toString() ??
            json['lastMessageText']?.toString() ??
            '',
        lastMessageSenderId:
            json['last_message_sender_id']?.toString() ??
            json['lastMessageSenderId']?.toString(),
        lastMessageAt:
            json['last_message_at']?.toString() ??
            json['lastMessageAt']?.toString() ??
            '',
        userLowLastReadAt:
            json['user_low_last_read_at']?.toString() ??
            json['userLowLastReadAt']?.toString() ??
            '',
        userHighLastReadAt:
            json['user_high_last_read_at']?.toString() ??
            json['userHighLastReadAt']?.toString() ??
            '',
        createdAt:
            json['created_at']?.toString() ??
            json['createdAt']?.toString() ??
            '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userLow': userLow,
        'userHigh': userHigh,
        if (roomId != null) 'roomId': roomId,
        'lastMessageText': lastMessageText,
        if (lastMessageSenderId != null)
          'lastMessageSenderId': lastMessageSenderId,
        'lastMessageAt': lastMessageAt,
        'userLowLastReadAt': userLowLastReadAt,
        'userHighLastReadAt': userHighLastReadAt,
        'createdAt': createdAt,
      };
}

class DmMessage {
  const DmMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    this.replyToId,
    this.replyPreview,
    this.isDeleted = false,
    required this.createdAt,
    this.sendStatus = DmSendStatus.sent,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final String? replyToId;
  final String? replyPreview;
  final bool isDeleted;
  final String createdAt;
  final DmSendStatus sendStatus;

  int get createdAtMs =>
      DateTime.tryParse(createdAt)?.millisecondsSinceEpoch ?? 0;

  bool isReadByPeer(DmConversation? conversation, String myId) {
    if (conversation == null ||
        senderId != myId ||
        sendStatus != DmSendStatus.sent) {
      return false;
    }
    return createdAtMs > 0 && createdAtMs <= conversation.peerLastReadMs(myId);
  }

  DmMessage copyWith({
    String? id,
    String? body,
    bool? isDeleted,
    String? createdAt,
    DmSendStatus? sendStatus,
  }) =>
      DmMessage(
        id: id ?? this.id,
        conversationId: conversationId,
        senderId: senderId,
        body: body ?? this.body,
        replyToId: replyToId,
        replyPreview: replyPreview,
        isDeleted: isDeleted ?? this.isDeleted,
        createdAt: createdAt ?? this.createdAt,
        sendStatus: sendStatus ?? this.sendStatus,
      );

  factory DmMessage.fromJson(Map<String, dynamic> json) => DmMessage(
        id: json['id']?.toString() ?? '',
        conversationId:
            json['conversation_id']?.toString() ??
            json['conversationId']?.toString() ??
            '',
        senderId:
            json['sender_id']?.toString() ?? json['senderId']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        replyToId:
            json['reply_to_id']?.toString() ?? json['replyToId']?.toString(),
        replyPreview:
            json['reply_preview']?.toString() ??
            json['replyPreview']?.toString(),
        isDeleted: json['is_deleted'] == true || json['isDeleted'] == true,
        createdAt:
            json['created_at']?.toString() ??
            json['createdAt']?.toString() ??
            '',
      );
}
