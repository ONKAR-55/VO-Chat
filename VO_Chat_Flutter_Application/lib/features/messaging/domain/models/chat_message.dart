enum MessageDeliveryStatus {
  sending,
  sent,
  delivered,
  read,
  failed;

  static MessageDeliveryStatus fromString(String val) {
    return switch (val.toLowerCase()) {
      'delivered' => MessageDeliveryStatus.delivered,
      'read' => MessageDeliveryStatus.read,
      'failed' => MessageDeliveryStatus.failed,
      'sending' => MessageDeliveryStatus.sending,
      _ => MessageDeliveryStatus.sent,
    };
  }
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final int sequenceNumber;
  final String envelopeType;
  final String payload;
  final DateTime clientTimestamp;
  final DateTime? serverTimestamp;
  final MessageDeliveryStatus deliveryStatus;
  final bool isMe;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.sequenceNumber,
    required this.payload,
    required this.clientTimestamp,
    this.serverTimestamp,
    this.envelopeType = 'text',
    this.deliveryStatus = MessageDeliveryStatus.sent,
    required this.isMe,
  });

  factory ChatMessage.fromJson(
    Map<String, dynamic> json, {
    required String currentUserId,
  }) {
    final sender = json['sender_id'] as String? ?? json['senderId'] as String;
    return ChatMessage(
      id: json['id'] as String,
      conversationId:
          json['conversation_id'] as String? ??
          json['conversationId'] as String,
      senderId: sender,
      sequenceNumber:
          (json['sequence_number'] as num?)?.toInt() ??
          (json['sequenceNumber'] as num?)?.toInt() ??
          0,
      envelopeType:
          json['envelope_type'] as String? ??
          json['envelopeType'] as String? ??
          'text',
      payload: json['payload'] as String,
      clientTimestamp: json['client_timestamp'] != null
          ? DateTime.parse(json['client_timestamp'] as String)
          : json['clientTimestamp'] != null
          ? DateTime.parse(json['clientTimestamp'] as String)
          : DateTime.now(),
      serverTimestamp: json['server_timestamp'] != null
          ? DateTime.parse(json['server_timestamp'] as String)
          : json['serverTimestamp'] != null
          ? DateTime.parse(json['serverTimestamp'] as String)
          : null,
      deliveryStatus: MessageDeliveryStatus.fromString(
        json['delivery_status'] as String? ??
            json['deliveryStatus'] as String? ??
            'sent',
      ),
      isMe: sender == currentUserId,
    );
  }

  ChatMessage copyWith({
    String? payload,
    MessageDeliveryStatus? deliveryStatus,
    int? sequenceNumber,
    DateTime? serverTimestamp,
  }) {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      sequenceNumber: sequenceNumber ?? this.sequenceNumber,
      payload: payload ?? this.payload,
      clientTimestamp: clientTimestamp,
      serverTimestamp: serverTimestamp ?? this.serverTimestamp,
      envelopeType: envelopeType,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      isMe: isMe,
    );
  }
}
