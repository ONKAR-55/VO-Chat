import fs from 'node:fs';
import { pool } from '../../database/index.js';
import { env } from '../../config/index.js';
import { logger } from '../../common/logging/index.js';
import { PushProvider, PushNotificationPayload } from './notification.types.js';
import { MockPushProvider } from './mock-push.provider.js';
import { FcmPushProvider } from './fcm-push.provider.js';

function createDefaultPushProvider(): PushProvider {
  let serviceAccountRaw = env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim();

  if (!serviceAccountRaw && env.FIREBASE_SERVICE_ACCOUNT_PATH) {
    try {
      serviceAccountRaw = fs.readFileSync(env.FIREBASE_SERVICE_ACCOUNT_PATH, 'utf8').trim();
    } catch (err) {
      logger.error({ err }, 'Failed to read FIREBASE_SERVICE_ACCOUNT_PATH');
    }
  }

  if (serviceAccountRaw) {
    try {
      return new FcmPushProvider(serviceAccountRaw);
    } catch (err) {
      logger.error({ err }, 'Failed to initialize FcmPushProvider; falling back to MockPushProvider');
    }
  } else if (env.NODE_ENV === 'production') {
    logger.warn(
      'Neither FIREBASE_SERVICE_ACCOUNT_JSON nor FIREBASE_SERVICE_ACCOUNT_PATH is configured in production; push notifications are using MockPushProvider'
    );
  }
  return new MockPushProvider();
}

export class NotificationService {
  private provider: PushProvider;

  constructor(provider?: PushProvider) {
    this.provider = provider ?? createDefaultPushProvider();
  }

  setProvider(provider: PushProvider): void {
    this.provider = provider;
  }

  getProvider(): PushProvider {
    return this.provider;
  }

  /**
   * Generates a privacy-preserving push payload.
   * STRICT ZERO-PLAINTEXT RULE:
   * Plaintext message contents, ciphertexts, and private keys MUST NEVER be included.
   */
  generateNotificationPayload(
    conversationId: string,
    scvEnabled: boolean,
    senderDisplayName: string | null,
    messageId: string,
    sequenceNumber: number
  ): PushNotificationPayload {
    if (scvEnabled) {
      // SCV-enabled conversations must not reveal sender identity or message preview
      return {
        title: 'VO Chat',
        body: 'You have a new secure message',
        data: {
          conversationId,
          messageId,
          sequenceNumber: sequenceNumber.toString(),
          type: 'new_message',
          timestamp: new Date().toISOString(),
        },
      };
    }

    // Standard E2EE conversation (sender name is safe to show, content remains encrypted)
    return {
      title: senderDisplayName ? senderDisplayName : 'VO Chat',
      body: 'New encrypted message received',
      data: {
        conversationId,
        messageId,
        sequenceNumber: sequenceNumber.toString(),
        type: 'new_message',
        timestamp: new Date().toISOString(),
      },
    };
  }

  /**
   * Dispatches push notifications to all offline/background devices of conversation partners.
   */
  async notifyNewMessage(
    conversationId: string,
    senderId: string,
    messageId: string,
    sequenceNumber: number
  ): Promise<void> {
    try {
      // 1. Fetch sender display name
      const senderRes = await pool.query<{ display_name: string | null; username: string | null }>(
        'SELECT display_name, username FROM users WHERE id = $1;',
        [senderId]
      );
      const senderName = senderRes.rows[0]?.display_name || senderRes.rows[0]?.username || null;

      // 2. Fetch all other members of this conversation and their SCV preference
      const membersRes = await pool.query<{
        user_id: string;
        scv_enabled: boolean;
      }>(
        `SELECT user_id, scv_enabled
         FROM conversation_members
         WHERE conversation_id = $1 AND user_id != $2;`,
        [conversationId, senderId]
      );

      for (const member of membersRes.rows) {
        // 3. Find active devices for this member with a registered push token
        const devicesRes = await pool.query<{
          id: string;
          push_token: string;
        }>(
          `SELECT id, push_token
           FROM devices
           WHERE user_id = $1 AND is_active = TRUE AND push_token IS NOT NULL;`,
          [member.user_id]
        );

        for (const device of devicesRes.rows) {
          const payload = this.generateNotificationPayload(
            conversationId,
            Boolean(member.scv_enabled),
            senderName,
            messageId,
            sequenceNumber
          );

          const result = await this.provider.send(device.push_token, payload);

          // 4. Handle expired or unregistered tokens automatically
          if (result.invalidToken) {
            logger.warn(
              { deviceId: device.id, userId: member.user_id },
              'Clearing invalid/expired push token from device'
            );
            await pool.query(
              'UPDATE devices SET push_token = NULL, updated_at = NOW() WHERE id = $1;',
              [device.id]
            );
          }
        }
      }
    } catch (err) {
      // Push notifications are best-effort wakeups; never crash the message flow
      logger.error({ err, conversationId, messageId }, 'Failed to dispatch push notifications');
    }
  }
}

export const notificationService = new NotificationService();
