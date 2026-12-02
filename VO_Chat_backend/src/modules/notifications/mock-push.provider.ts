import { PushProvider, PushNotificationPayload, NotificationDeliveryResult } from './notification.types.js';
import { logger } from '../../common/logging/index.js';

function maskToken(token: string): string {
  return token.length > 8 ? `${token.slice(0, 6)}...[REDACTED]` : '[REDACTED]';
}

export class MockPushProvider implements PushProvider {
  readonly name = 'mock';
  public sentHistory: Array<{ pushToken: string; payload: PushNotificationPayload; timestamp: Date }> = [];
  public invalidTokens: Set<string> = new Set();
  public failNext = false;

  async send(pushToken: string, payload: PushNotificationPayload): Promise<NotificationDeliveryResult> {
    if (this.failNext) {
      this.failNext = false;
      return { success: false, error: 'Simulated network failure' };
    }

    if (this.invalidTokens.has(pushToken)) {
      logger.warn({ pushToken: maskToken(pushToken) }, '[PUSH-MOCK] Invalid/unregistered token detected');
      return {
        success: false,
        error: 'Registration token is no longer valid (UNREGISTERED)',
        invalidToken: true,
      };
    }

    this.sentHistory.push({
      pushToken,
      payload,
      timestamp: new Date(),
    });

    logger.debug(
      { pushToken: maskToken(pushToken), title: payload.title, type: payload.data.type },
      '[PUSH-MOCK] Notification dispatched successfully'
    );

    return {
      success: true,
      messageId: `mock-msg-${Date.now()}-${Math.random().toString(36).substring(7)}`,
    };
  }

  clearHistory(): void {
    this.sentHistory = [];
  }

  registerInvalidToken(token: string): void {
    this.invalidTokens.add(token);
  }
}
