class ConversationPartner {
  final String id;
  final String phoneNumber;
  final String? displayName;

  const ConversationPartner({
    required this.id,
    required this.phoneNumber,
    this.displayName,
  });

  factory ConversationPartner.fromJson(Map<String, dynamic> json) {
    return ConversationPartner(
      id: json['id'] as String,
      phoneNumber: json['phoneNumber'] as String,
      displayName: json['displayName'] as String?,
    );
  }

  String get nameOrPhone => displayName != null && displayName!.isNotEmpty ? displayName! : phoneNumber;
}

class ConversationLastMessage {
  final String id;
  final int sequenceNumber;
  final String payload;
  final DateTime serverTimestamp;
  final String senderId;
  final String deliveryStatus;

  const ConversationLastMessage({
    required this.id,
    required this.sequenceNumber,
    required this.payload,
    required this.serverTimestamp,
    required this.senderId,
    required this.deliveryStatus,
  });

  factory ConversationLastMessage.fromJson(Map<String, dynamic> json) {
    final timestampStr = json['serverTimestamp'] ?? json['server_timestamp'] ?? json['createdAt'] ?? json['created_at'];
    return ConversationLastMessage(
      id: json['id'] as String,
      sequenceNumber: (json['sequenceNumber'] as num?)?.toInt() ?? 0,
      payload: json['payload'] as String? ?? '',
      serverTimestamp: timestampStr != null ? DateTime.parse(timestampStr as String) : DateTime.now(),
      senderId: json['senderId'] as String? ?? json['sender_id'] as String? ?? '',
      deliveryStatus: json['deliveryStatus'] as String? ?? json['delivery_status'] as String? ?? 'sent',
    );
  }
}

class Conversation {
  final String id;
  final String type;
  final DateTime updatedAt;
  final bool scvEnabled;
  final int unreadCount;
  final ConversationPartner partner;
  final ConversationLastMessage? lastMessage;

  const Conversation({
    required this.id,
    required this.type,
    required this.updatedAt,
    required this.scvEnabled,
    required this.unreadCount,
    required this.partner,
    this.lastMessage,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      id: json['id'] as String,
      type: json['type'] as String? ?? 'direct',
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : DateTime.now(),
      scvEnabled: json['scvEnabled'] as bool? ?? false,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      partner: ConversationPartner.fromJson(json['partner'] as Map<String, dynamic>),
      lastMessage: json['lastMessage'] != null
          ? ConversationLastMessage.fromJson(json['lastMessage'] as Map<String, dynamic>)
          : null,
    );
  }

  Conversation copyWith({
    bool? scvEnabled,
    int? unreadCount,
    ConversationLastMessage? lastMessage,
    DateTime? updatedAt,
  }) {
    return Conversation(
      id: id,
      type: type,
      updatedAt: updatedAt ?? this.updatedAt,
      scvEnabled: scvEnabled ?? this.scvEnabled,
      unreadCount: unreadCount ?? this.unreadCount,
      partner: partner,
      lastMessage: lastMessage ?? this.lastMessage,
    );
  }
}
