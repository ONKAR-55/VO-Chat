export interface PushNotificationPayload {
  title: string;
  body: string;
  data: {
    conversationId: string;
    messageId: string;
    sequenceNumber: string;
    type: 'new_message' | 'sync_request';
    timestamp: string;
    [key: string]: string;
  };
}

export interface NotificationDeliveryResult {
  success: boolean;
  messageId?: string;
  error?: string;
  invalidToken?: boolean;
}

export interface PushProvider {
  name: string;
  send(pushToken: string, payload: PushNotificationPayload): Promise<NotificationDeliveryResult>;
}
