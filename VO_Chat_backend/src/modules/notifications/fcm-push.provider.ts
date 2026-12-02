import crypto from 'node:crypto';
import { logger } from '../../common/logging/index.js';
import { NotificationDeliveryResult, PushNotificationPayload, PushProvider } from './notification.types.js';

interface ServiceAccountConfig {
  project_id: string;
  private_key: string;
  client_email: string;
}

/**
 * Production Firebase Cloud Messaging (FCM HTTP v1) Push Provider.
 * Uses Node.js native RS256 signing for Google OAuth2 service account tokens (zero external deps).
 */
export class FcmPushProvider implements PushProvider {
  readonly name = 'fcm-v1';
  private readonly account: ServiceAccountConfig;
  private cachedAccessToken: string | null = null;
  private tokenExpiresAtMs = 0;

  constructor(serviceAccountJson: string) {
    const parsed = JSON.parse(serviceAccountJson) as Partial<ServiceAccountConfig>;
    if (!parsed.project_id || !parsed.private_key || !parsed.client_email) {
      throw new Error('FIREBASE_SERVICE_ACCOUNT_JSON must contain project_id, private_key, and client_email');
    }
    this.account = {
      project_id: parsed.project_id,
      private_key: parsed.private_key.replace(/\\n/g, '\n'),
      client_email: parsed.client_email,
    };
  }

  private async getAccessToken(): Promise<string> {
    if (this.cachedAccessToken && Date.now() < this.tokenExpiresAtMs - 60_000) {
      return this.cachedAccessToken;
    }

    const nowSec = Math.floor(Date.now() / 1000);
    const header = Buffer.from(JSON.stringify({ alg: 'RS256', typ: 'JWT' })).toString('base64url');
    const claimSet = Buffer.from(
      JSON.stringify({
        iss: this.account.client_email,
        scope: 'https://www.googleapis.com/auth/firebase.messaging',
        aud: 'https://oauth2.googleapis.com/token',
        iat: nowSec,
        exp: nowSec + 3600,
      })
    ).toString('base64url');

    const unsignedJwt = `${header}.${claimSet}`;
    const signature = crypto
      .createSign('RSA-SHA256')
      .update(unsignedJwt)
      .sign(this.account.private_key, 'base64url');

    const assertion = `${unsignedJwt}.${signature}`;
    const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion,
      }).toString(),
    });

    if (!tokenRes.ok) {
      throw new Error(`Failed to fetch Google OAuth2 token (${tokenRes.status})`);
    }

    const data = (await tokenRes.json()) as { access_token: string; expires_in: number };
    this.cachedAccessToken = data.access_token;
    this.tokenExpiresAtMs = Date.now() + (data.expires_in ?? 3600) * 1000;
    return this.cachedAccessToken;
  }

  async send(pushToken: string, payload: PushNotificationPayload): Promise<NotificationDeliveryResult> {
    try {
      const accessToken = await this.getAccessToken();
      const endpoint = `https://fcm.googleapis.com/v1/projects/${this.account.project_id}/messages:send`;

      const fcmRes = await fetch(endpoint, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token: pushToken,
            notification: {
              title: payload.title,
              body: payload.body,
            },
            data: payload.data,
            android: {
              priority: 'high',
            },
            apns: {
              payload: {
                aps: {
                  'mutable-content': 1,
                },
              },
            },
          },
        }),
      });

      if (fcmRes.ok) {
        const okJson = (await fcmRes.json()) as { name?: string };
        return { success: true, messageId: okJson.name };
      }

      const errText = await fcmRes.text();
      const isUnregistered =
        fcmRes.status === 404 ||
        errText.includes('UNREGISTERED') ||
        errText.includes('INVALID_ARGUMENT');

      return {
        success: false,
        error: `FCM HTTP ${fcmRes.status}`,
        invalidToken: isUnregistered,
      };
    } catch (err) {
      logger.error({ err }, 'FCM push delivery failed');
      return {
        success: false,
        error: err instanceof Error ? err.message : 'FCM delivery error',
      };
    }
  }
}
