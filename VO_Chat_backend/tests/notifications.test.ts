import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/app/app.js';
import { pool, closeDatabasePool } from '../src/database/index.js';
import { generateAccessToken } from '../src/common/auth/crypto.js';
import {
  NotificationService,
  MockPushProvider,
} from '../src/modules/notifications/index.js';

describe('Phase 6 Notifications & Push Token Management', () => {
  let server: http.Server;
  let baseUrl: string;

  const testUserId = 'a1111111-1111-4111-8111-111111111111';
  const testDeviceId = 'a2222222-2222-4222-8222-222222222222';
  const testSessionId = 'a5555555-5555-4555-8555-555555555555';
  const otherDeviceId = 'a3333333-3333-4333-8333-333333333333';

  let userToken: string;
  const originalQuery = pool.query.bind(pool);

  // In-memory mock DB state
  const mockDb = {
    users: new Map<string, { id: string; display_name: string; username?: string }>(),
    devices: new Map<string, { id: string; user_id: string; push_token: string | null; is_active: boolean }>(),
    sessions: new Map<string, { id: string; user_id: string; device_id: string; is_revoked: boolean }>(),
    conversation_members: [] as Array<{ conversation_id: string; user_id: string; scv_enabled: boolean }>,
    messages: [] as Array<{
      id: string;
      conversation_id: string;
      sender_id: string;
      sequence_number: number;
      envelope_type: string;
      payload: string;
      client_timestamp: string;
      server_timestamp: string;
      delivery_status: string;
    }>,
  };

  before(async () => {
    // Install in-memory database mock for network independence
    // @ts-expect-error - mock override for test isolation
    pool.query = async (text: string, params: unknown[] = []) => {
      const q = text.toLowerCase().replace(/\s+/g, ' ');

      // Sessions check for auth middleware
      if (q.includes('from sessions where id = $1')) {
        const session = mockDb.sessions.get(params[0] as string);
        return { rows: session ? [{ is_revoked: session.is_revoked }] : [] } as any;
      }

      // Devices ownership check
      if (q.includes('from devices where id = $1 and user_id = $2')) {
        const device = mockDb.devices.get(params[0] as string);
        if (device && device.user_id === params[1]) {
          return { rows: [{ id: device.id }] } as any;
        }
        return { rows: [] } as any;
      }

      // Device push_token lookup
      if (q.includes('select push_token from devices where id = $1')) {
        const device = mockDb.devices.get(params[0] as string);
        return { rows: device ? [{ push_token: device.push_token }] : [] } as any;
      }

      // Token deduplication
      if (q.includes('where push_token = $1 and id != $2')) {
        const token = params[0] as string;
        const targetId = params[1] as string;
        for (const [id, dev] of mockDb.devices.entries()) {
          if (dev.push_token === token && id !== targetId) {
            dev.push_token = null;
          }
        }
        return { rows: [] } as any;
      }

      // Update push_token
      if (q.includes('update devices') && q.includes('push_token = $1') && q.includes('where id = $2')) {
        const token = params[0] as string;
        const id = params[1] as string;
        const dev = mockDb.devices.get(id);
        if (dev) dev.push_token = token;
        return { rows: [] } as any;
      }

      // Clear push_token
      if (q.includes('update devices') && q.includes('push_token = null') && q.includes('where id = $1')) {
        const id = params[0] as string;
        const dev = mockDb.devices.get(id);
        if (dev) dev.push_token = null;
        return { rows: [] } as any;
      }

      // Fetch sender display name
      if (q.includes('from users where id = $1')) {
        const user = mockDb.users.get(params[0] as string);
        return { rows: user ? [{ display_name: user.display_name, username: user.username }] : [] } as any;
      }

      // Fetch conversation members
      if (q.includes('from conversation_members where conversation_id = $1 and user_id != $2')) {
        const convId = params[0] as string;
        const senderId = params[1] as string;
        const members = mockDb.conversation_members.filter(
          (m) => m.conversation_id === convId && m.user_id !== senderId
        );
        return { rows: members } as any;
      }

      // Membership verification for sync/messages
      if (q.includes('from conversation_members where conversation_id = $1 and user_id = $2')) {
        const convId = params[0] as string;
        const userId = params[1] as string;
        const member = mockDb.conversation_members.find(
          (m) => m.conversation_id === convId && m.user_id === userId
        );
        return { rows: member ? [{ id: 'mem-1', last_read_sequence_number: 0 }] : [] } as any;
      }

      // Fetch active devices for member
      if (q.includes('from devices where user_id = $1 and is_active = true and push_token is not null')) {
        const userId = params[0] as string;
        const devices = Array.from(mockDb.devices.values()).filter(
          (d) => d.user_id === userId && d.is_active && d.push_token !== null
        );
        return { rows: devices } as any;
      }

      // Messages sync query
      if (q.includes('from messages where conversation_id = $1 and sequence_number > $2')) {
        const convId = params[0] as string;
        const sinceSeq = Number(params[1]);
        const matched = mockDb.messages
          .filter((m) => m.conversation_id === convId && m.sequence_number > sinceSeq)
          .sort((a, b) => a.sequence_number - b.sequence_number);
        return { rows: matched } as any;
      }

      return { rows: [] } as any;
    };

    const app = createApp();
    server = http.createServer(app);
    await new Promise<void>((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        const addr = server.address();
        if (typeof addr === 'object' && addr !== null) {
          baseUrl = `http://127.0.0.1:${addr.port}`;
        }
        resolve();
      });
    });

    userToken = generateAccessToken({
      userId: testUserId,
      deviceId: testDeviceId,
      sessionId: testSessionId,
    });

    // Seed mock database
    mockDb.users.set(testUserId, { id: testUserId, display_name: 'Test Notification User' });
    mockDb.devices.set(testDeviceId, { id: testDeviceId, user_id: testUserId, push_token: null, is_active: true });
    mockDb.devices.set(otherDeviceId, { id: otherDeviceId, user_id: testUserId, push_token: null, is_active: true });
    mockDb.sessions.set(testSessionId, { id: testSessionId, user_id: testUserId, device_id: testDeviceId, is_revoked: false });
  });

  after(async () => {
    // Restore original pool query
    pool.query = originalQuery;
    await new Promise<void>((resolve) => server.close(() => resolve()));
    await closeDatabasePool();
  });

  describe('Privacy-Preserving Notification Payload Generation', () => {
    const service = new NotificationService();

    test('SCV-enabled conversation generates strictly generic text without sender name or preview', () => {
      const payload = service.generateNotificationPayload(
        'c1111111-1111-1111-1111-111111111111',
        true, // scvEnabled = true
        'Secret Alice',
        'm1111111-1111-1111-1111-111111111111',
        42
      );

      assert.equal(payload.title, 'VO Chat');
      assert.equal(payload.body, 'You have a new secure message');
      assert.equal(payload.data.conversationId, 'c1111111-1111-1111-1111-111111111111');
      assert.equal(payload.data.messageId, 'm1111111-1111-1111-1111-111111111111');
      assert.equal(payload.data.sequenceNumber, '42');
      assert.equal(payload.data.type, 'new_message');

      // Zero-plaintext verification: ensures no body, ciphertext, or keys are exposed
      assert.equal((payload.data as Record<string, unknown>)['payload'], undefined);
      assert.equal((payload.data as Record<string, unknown>)['ciphertext'], undefined);
      assert.equal((payload.data as Record<string, unknown>)['plaintext'], undefined);
    });

    test('Standard E2EE conversation includes sender name but conceals message text', () => {
      const payload = service.generateNotificationPayload(
        'c2222222-2222-2222-2222-222222222222',
        false, // scvEnabled = false
        'Bob',
        'm2222222-2222-2222-2222-222222222222',
        10
      );

      assert.equal(payload.title, 'Bob');
      assert.equal(payload.body, 'New encrypted message received');
      assert.equal(payload.data.sequenceNumber, '10');
      assert.equal((payload.data as Record<string, unknown>)['payload'], undefined);
    });
  });

  describe('Device Push Token REST API Endpoints', () => {
    test('PUT /devices/:deviceId/push-token rejects unauthenticated caller', async () => {
      const res = await fetch(`${baseUrl}/api/v1/devices/${testDeviceId}/push-token`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ pushToken: 'fcm-token-test-123' }),
      });
      assert.equal(res.status, 401);
    });

    test('PUT /devices/:deviceId/push-token rejects empty token', async () => {
      const res = await fetch(`${baseUrl}/api/v1/devices/${testDeviceId}/push-token`, {
        method: 'PUT',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${userToken}`,
        },
        body: JSON.stringify({ pushToken: '   ' }),
      });
      assert.equal(res.status, 400);
    });

    test('PUT /devices/:deviceId/push-token successfully updates push token', async () => {
      const res = await fetch(`${baseUrl}/api/v1/devices/${testDeviceId}/push-token`, {
        method: 'PUT',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${userToken}`,
        },
        body: JSON.stringify({ pushToken: 'fcm-sample-token-active-123' }),
      });
      assert.equal(res.status, 200);
      const data = await res.json() as { success: boolean };
      assert.equal(data.success, true);

      assert.equal(mockDb.devices.get(testDeviceId)?.push_token, 'fcm-sample-token-active-123');
    });

    test('PUT /devices/:deviceId/push-token deduplicates token from other devices', async () => {
      // Assign token to otherDeviceId first
      mockDb.devices.get(otherDeviceId)!.push_token = 'shared-fcm-token-xyz';

      // Now register that exact token to testDeviceId
      const res = await fetch(`${baseUrl}/api/v1/devices/${testDeviceId}/push-token`, {
        method: 'PUT',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${userToken}`,
        },
        body: JSON.stringify({ pushToken: 'shared-fcm-token-xyz' }),
      });
      assert.equal(res.status, 200);

      // Check other device had its token cleared
      assert.equal(mockDb.devices.get(otherDeviceId)?.push_token, null);
      // Check test device now has it
      assert.equal(mockDb.devices.get(testDeviceId)?.push_token, 'shared-fcm-token-xyz');
    });

    test('DELETE /devices/:deviceId/push-token clears token on logout/revocation', async () => {
      const res = await fetch(`${baseUrl}/api/v1/devices/${testDeviceId}/push-token`, {
        method: 'DELETE',
        headers: {
          Authorization: `Bearer ${userToken}`,
        },
      });
      assert.equal(res.status, 200);
      assert.equal(mockDb.devices.get(testDeviceId)?.push_token, null);
    });
  });

  describe('Mock Push Provider & Invalid Token Invalidation', () => {
    test('MockPushProvider records delivered notifications', async () => {
      const mockProvider = new MockPushProvider();
      const payload = {
        title: 'VO Chat',
        body: 'New encrypted message received',
        data: {
          conversationId: 'c1',
          messageId: 'm1',
          sequenceNumber: '1',
          type: 'new_message' as const,
          timestamp: new Date().toISOString(),
        },
      };

      const result = await mockProvider.send('token-alpha', payload);
      assert.equal(result.success, true);
      assert.equal(mockProvider.sentHistory.length, 1);
      assert.equal(mockProvider.sentHistory[0].pushToken, 'token-alpha');
      assert.equal(mockProvider.sentHistory[0].payload.title, 'VO Chat');
    });

    test('Invalid/unregistered token returns invalidToken flag and clears token in DB', async () => {
      const mockProvider = new MockPushProvider();
      const invalidToken = 'expired-stale-fcm-token-999';
      mockProvider.registerInvalidToken(invalidToken);

      // Assign invalid token to otherDeviceId
      mockDb.devices.get(otherDeviceId)!.push_token = invalidToken;

      const testService = new NotificationService(mockProvider);
      const convId = 'c9999999-9999-9999-9999-999999999999';
      const senderId = 'b1111111-1111-1111-1111-111111111111';

      mockDb.users.set(senderId, { id: senderId, display_name: 'Sender Person' });
      mockDb.conversation_members.push(
        { conversation_id: convId, user_id: senderId, scv_enabled: false },
        { conversation_id: convId, user_id: testUserId, scv_enabled: true }
      );

      // Dispatch notification
      await testService.notifyNewMessage(convId, senderId, 'msg-sync-1', 1);

      // Check that the invalid token was automatically cleared from devices table
      assert.equal(mockDb.devices.get(otherDeviceId)?.push_token, null);
    });
  });

  describe('Offline Message Synchronization Endpoint', () => {
    test('GET /messages/:conversationId/sync returns 401 without auth', async () => {
      const res = await fetch(`${baseUrl}/api/v1/messages/c111/sync`);
      assert.equal(res.status, 401);
    });

    test('GET /messages/:conversationId/sync returns messages after sinceSequence', async () => {
      const convId = 'c8888888-8888-8888-8888-888888888888';
      mockDb.conversation_members.push({
        conversation_id: convId,
        user_id: testUserId,
        scv_enabled: false,
      });

      // Seed 3 messages with sequences 1, 2, 3
      mockDb.messages.push(
        {
          id: 'm1111111-0000-0000-0000-000000000001',
          conversation_id: convId,
          sender_id: testUserId,
          sequence_number: 1,
          envelope_type: 'text',
          payload: 'enc-1',
          client_timestamp: new Date().toISOString(),
          server_timestamp: new Date().toISOString(),
          delivery_status: 'sent',
        },
        {
          id: 'm1111111-0000-0000-0000-000000000002',
          conversation_id: convId,
          sender_id: testUserId,
          sequence_number: 2,
          envelope_type: 'text',
          payload: 'enc-2',
          client_timestamp: new Date().toISOString(),
          server_timestamp: new Date().toISOString(),
          delivery_status: 'sent',
        },
        {
          id: 'm1111111-0000-0000-0000-000000000003',
          conversation_id: convId,
          sender_id: testUserId,
          sequence_number: 3,
          envelope_type: 'text',
          payload: 'enc-3',
          client_timestamp: new Date().toISOString(),
          server_timestamp: new Date().toISOString(),
          delivery_status: 'sent',
        }
      );

      // Fetch messages sinceSequence=1
      const res = await fetch(`${baseUrl}/api/v1/messages/${convId}/sync?sinceSequence=1`, {
        headers: { Authorization: `Bearer ${userToken}` },
      });

      assert.equal(res.status, 200);
      const json = (await res.json()) as { success: boolean; data: Array<{ sequence_number: number }> };
      assert.equal(json.success, true);
      assert.equal(json.data.length, 2);
      assert.equal(Number(json.data[0].sequence_number), 2);
      assert.equal(Number(json.data[1].sequence_number), 3);
    });
  });
});
