import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/app/app.js';
import { pool } from '../src/database/index.js';
import {
  hashPassword,
  verifyPassword,
  generateAccessToken,
  hashPhoneNumber,
  encryptPhoneNumber,
  decryptPhoneNumber,
} from '../src/common/auth/crypto.js';

describe('Phase 7 Comprehensive Backend Endpoints E2E Suite', () => {
  let server: http.Server;
  let baseUrl: string;

  const originalQuery = pool.query.bind(pool);
  const originalConnect = pool.connect.bind(pool);

  // In-memory data store for self-contained, lightning-fast testing
  const mockDb = {
    users: new Map<string, any>(),
    devices: new Map<string, any>(),
    sessions: new Map<string, any>(),
    conversations: new Map<string, any>(),
    conversation_members: [] as any[],
    conversation_sequences: new Map<string, number>(),
    messages: [] as any[],
    device_key_bundles: new Map<string, any>(),
    one_time_prekeys: [] as any[],
    blocked_users: [] as any[],
  };

  let aliceAccessToken: string;
  const aliceUserId = 'u1111111-1111-4111-8111-111111111111';
  const aliceDeviceId = 'd1111111-1111-4111-8111-111111111111';
  const aliceSessionId = 's1111111-1111-4111-8111-111111111111';

  let bobAccessToken: string;
  const bobUserId = 'u2222222-2222-4222-8222-222222222222';
  const bobDeviceId = 'd2222222-2222-4222-8222-222222222222';
  const bobSessionId = 's2222222-2222-4222-8222-222222222222';

  const testConversationId = 'c1111111-1111-4111-8111-111111111111';

  before(async () => {
    // Intercept database queries for in-memory isolation
    // @ts-expect-error - mock override for test isolation
    pool.query = async (text: string, params: unknown[] = []) => {
      const q = text.toLowerCase().replace(/\s+/g, ' ');

      // 1. Health check
      if (q.includes('select 1 as health_check')) {
        return { rows: [{ health_check: 1 }] } as any;
      }

      // 2. Auth: Check session revocation
      if (q.includes('from sessions where id = $1')) {
        const sess = mockDb.sessions.get(params[0] as string);
        return { rows: sess ? [{ is_revoked: sess.is_revoked }] : [] } as any;
      }

      // 3. Auth: Lookup user by phone number / hash (CR-002)
      if (!q.includes('id != $1') && q.includes('from users where') && (q.includes('phone_number_hash') || q.includes('phone_number ='))) {
        const hashOrPhone = params[0] as string;
        const phone = (params[1] as string) || hashOrPhone;
        const user = Array.from(mockDb.users.values()).find(
          (u) =>
            u.phone_number_hash === hashOrPhone ||
            u.phone_number === phone ||
            u.phone_number === hashOrPhone
        );
        return { rows: user ? [user] : [] } as any;
      }

      // 4. Auth: Register user insert (CR-002)
      if (q.includes('insert into users')) {
        const id = `u-${Date.now()}`;
        const user = {
          id,
          phone_number_encrypted: params[0],
          phone_number_hash: params[1],
          phone_number: '+10000000099',
          password_hash: params[2],
          password_salt: params[3],
          display_name: params[4],
          status: 'active',
          created_at: new Date().toISOString(),
          updated_at: new Date().toISOString(),
        };
        mockDb.users.set(id, user);
        return { rows: [user] } as any;
      }

      // 4b. Users: Update users (Password / Phone / Profile)
      if (q.includes('update users')) {
        const userId = params[params.length - 1] as string;
        const user = mockDb.users.get(userId);
        if (user) {
          if (q.includes('password_hash = $1')) {
            user.password_hash = params[0];
            user.password_salt = params[1];
          }
          if (q.includes('phone_number_encrypted = $1')) {
            user.phone_number_encrypted = params[0];
            user.phone_number_hash = params[1];
          }
          if (q.includes('display_name = coalesce($1')) {
            if (params[0]) user.display_name = params[0];
          }
        }
        return { rows: user ? [user] : [] } as any;
      }

      // 4c. Blocked users (CR-006)
      if (q.includes('insert into blocked_users')) {
        const entry = { id: `b-${Date.now()}`, blocker_id: params[0], blocked_id: params[1], created_at: new Date() };
        mockDb.blocked_users.push(entry);
        return { rows: [entry] } as any;
      }
      if (q.includes('delete from blocked_users')) {
        mockDb.blocked_users = mockDb.blocked_users.filter(
          (b: any) => !(b.blocker_id === params[0] && b.blocked_id === params[1])
        );
        return { rows: [] } as any;
      }
      if (q.includes('from blocked_users')) {
        const matched = mockDb.blocked_users
          .filter((b: any) => b.blocker_id === params[0])
          .map((b: any) => {
            const u = mockDb.users.get(b.blocked_id);
            return {
              id: b.blocked_id,
              phone_number_encrypted: u?.phone_number_encrypted,
              phone_number: u?.phone_number,
              display_name: u?.display_name,
              created_at: b.created_at,
            };
          });
        return { rows: matched } as any;
      }

      // 5. Devices: Upsert device
      if (q.includes('insert into devices')) {
        const devId = `dev-${Date.now()}-${Math.random().toString(36).substring(7)}`;
        const dev = {
          id: devId,
          user_id: params[0],
          device_identifier: params[1],
          device_name: params[2],
          platform: params[3] || 'android',
          push_token: params[4] || null,
          is_active: true,
          last_seen_at: new Date(),
          created_at: new Date(),
          updated_at: new Date(),
        };
        mockDb.devices.set(devId, dev);
        return { rows: [dev] } as any;
      }

      // 6. Sessions: Insert session
      if (q.includes('insert into sessions')) {
        const sessId = `sess-${Date.now()}-${Math.random().toString(36).substring(7)}`;
        const sess = {
          id: sessId,
          user_id: params[0],
          device_id: params[1],
          refresh_token_hash: params[2],
          user_agent: params[3],
          ip_address: params[4],
          expires_at: params[5],
          is_revoked: false,
        };
        mockDb.sessions.set(sessId, sess);
        return { rows: [sess] } as any;
      }

      // 7. Users: Me profile query
      if (q.includes('from users where id = $1')) {
        const user = mockDb.users.get(params[0] as string);
        return { rows: user ? [user] : [] } as any;
      }

      // 8. Users: Search users by phone number hash (CR-004)
      if (q.includes('from users where id != $1')) {
        const currentUserId = params[0] as string;
        const qHash = params[1] as string;
        const qPhone = params[2] as string;
        const matched = Array.from(mockDb.users.values()).filter(
          (u) =>
            u.id !== currentUserId &&
            (u.phone_number_hash === qHash || u.phone_number === qPhone || u.phone_number === qHash)
        );
        return { rows: matched } as any;
      }

      // 9. Devices: List user devices
      if (q.includes('from devices where user_id = $1')) {
        const devs = Array.from(mockDb.devices.values()).filter((d) => d.user_id === params[0] && d.is_active);
        return { rows: devs } as any;
      }

      // 10. Devices: Check device ownership
      if (q.includes('select id from devices where id = $1 and user_id = $2')) {
        const d = mockDb.devices.get(params[0] as string);
        if (d && d.user_id === params[1]) {
          return { rows: [{ id: d.id }] } as any;
        }
        return { rows: [] } as any;
      }

      // 11. Devices: Update push token
      if (q.includes('update devices set push_token = $1') && q.includes('where id = $2')) {
        const dev = mockDb.devices.get(params[1] as string);
        if (dev) dev.push_token = params[0];
        return { rows: [] } as any;
      }

      // 12. Devices: Clear push token
      if (q.includes('update devices set push_token = null') && q.includes('where id = $1')) {
        const dev = mockDb.devices.get(params[0] as string);
        if (dev) dev.push_token = null;
        return { rows: [] } as any;
      }

      // 13. Devices: Revoke or deactivate device on logout
      if (q.includes('update devices set is_active = false') && q.includes('where id = $1')) {
        const dev = mockDb.devices.get(params[0] as string);
        if (dev) {
          dev.is_active = false;
          dev.push_token = null;
        }
        return { rows: [] } as any;
      }

      // 14. Sessions: Revoke session on logout
      if (q.includes('update sessions set is_revoked = true') && q.includes('where id = $1')) {
        const sess = mockDb.sessions.get(params[0] as string);
        if (sess) {
          sess.is_revoked = true;
          return { rows: [{ device_id: sess.device_id }] } as any;
        }
        return { rows: [] } as any;
      }

      // 14b. Sessions: Check active sessions remaining for device
      if (q.includes('from sessions') && q.includes('where device_id = $1') && q.includes('is_revoked = false')) {
        const remaining = Array.from(mockDb.sessions.values()).filter(
          (s) => s.device_id === params[0] && !s.is_revoked
        );
        return { rows: remaining } as any;
      }

      // 14c. Sessions: Revoke sessions for device
      if (q.includes('update sessions set is_revoked = true where device_id = $1')) {
        for (const sess of mockDb.sessions.values()) {
          if (sess.device_id === params[0]) sess.is_revoked = true;
        }
        return { rows: [] } as any;
      }

      // 15. Key Bundles: Upsert device key bundle
      if (q.includes('insert into device_key_bundles')) {
        const bundle = {
          device_id: params[0],
          user_id: params[1],
          identity_key: params[2],
          signed_prekey_id: params[3],
          signed_prekey: params[4],
          signed_prekey_signature: params[5],
        };
        mockDb.device_key_bundles.set(params[0] as string, bundle);
        return { rows: [bundle] } as any;
      }

      // 16. Key Bundles: Insert one-time prekeys
      if (q.includes('insert into one_time_prekeys')) {
        const otpk = {
          id: `otpk-${Date.now()}-${Math.random()}`,
          device_id: params[0],
          user_id: params[1],
          key_id: Number(params[2]),
          public_key: params[3],
          is_consumed: false,
        };
        mockDb.one_time_prekeys.push(otpk);
        return { rows: [otpk] } as any;
      }

      // 17. Key Bundles: Count unconsumed
      if (q.includes('count(*)') && q.includes('from one_time_prekeys where device_id = $1 and is_consumed = false')) {
        const count = mockDb.one_time_prekeys.filter((k) => k.device_id === params[0] && !k.is_consumed).length;
        return { rows: [{ count: String(count) }] } as any;
      }

      // 18. Key Bundles: Get user prekey bundles
      if (q.includes('from device_key_bundles') && q.includes('where dkb.user_id = $1')) {
        const bundles = Array.from(mockDb.device_key_bundles.values()).filter((b) => b.user_id === params[0]);
        return { rows: bundles } as any;
      }

      // 19. Key Bundles: Claim one OTPK
      if (q.includes('update one_time_prekeys set is_consumed = true')) {
        const devId = params[0] as string;
        const available = mockDb.one_time_prekeys.filter((k) => k.device_id === devId && !k.is_consumed);
        available.sort((a, b) => a.key_id - b.key_id);
        const claimed = available[0];
        if (claimed) {
          claimed.is_consumed = true;
          return { rows: [{ key_id: claimed.key_id, public_key: claimed.public_key }] } as any;
        }
        return { rows: [] } as any;
      }

      // 20. Conversations: Membership check
      if (q.includes('from conversation_members where conversation_id = $1 and user_id = $2')) {
        const m = mockDb.conversation_members.find((row) => row.conversation_id === params[0] && row.user_id === params[1]);
        return { rows: m ? [m] : [] } as any;
      }

      // 21. Conversations: Partner members
      if (q.includes('from conversation_members where conversation_id = $1 and user_id != $2')) {
        const partners = mockDb.conversation_members.filter((row) => row.conversation_id === params[0] && row.user_id !== params[1]);
        return { rows: partners } as any;
      }

      // 22. Conversations: Toggle SCV
      if (q.includes('update conversation_members set scv_enabled = $1')) {
        const m = mockDb.conversation_members.find((row) => row.conversation_id === params[1] && row.user_id === params[2]);
        if (m) {
          m.scv_enabled = Boolean(params[0]);
          return { rows: [{ scv_enabled: m.scv_enabled }] } as any;
        }
        return { rows: [] } as any;
      }

      // 23. Messages: Next sequence number
      if (q.includes('insert into conversation_sequences')) {
        const convId = params[0] as string;
        const nextSeq = (mockDb.conversation_sequences.get(convId) || 0) + 1;
        mockDb.conversation_sequences.set(convId, nextSeq);
        return { rows: [{ current_sequence: String(nextSeq) }] } as any;
      }

      // 24. Messages: Insert message
      if (q.includes('insert into messages')) {
        const msg = {
          id: params[0],
          conversation_id: params[1],
          sender_id: params[2],
          sender_device_id: params[3],
          sequence_number: Number(params[4]),
          envelope_type: params[5],
          payload: params[6],
          client_timestamp: params[7],
          server_timestamp: new Date().toISOString(),
          delivery_status: 'sent',
        };
        mockDb.messages.push(msg);
        return { rows: [msg] } as any;
      }

      // 25. Messages: History query
      if (q.includes('from messages where conversation_id = $1 order by sequence_number desc')) {
        const msgs = mockDb.messages
          .filter((m) => m.conversation_id === params[0])
          .sort((a, b) => b.sequence_number - a.sequence_number);
        return { rows: msgs } as any;
      }

      // 26. Messages: Sync query
      if (q.includes('from messages where conversation_id = $1 and sequence_number > $2')) {
        const msgs = mockDb.messages
          .filter((m) => m.conversation_id === params[0] && m.sequence_number > Number(params[1]))
          .sort((a, b) => a.sequence_number - b.sequence_number);
        return { rows: msgs } as any;
      }

      // Default fallback
      return { rows: [] } as any;
    };

    // @ts-expect-error - mock connect
    pool.connect = async () => ({
      query: pool.query,
      release: () => { },
    });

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

    // Seed test users, devices & tokens
    const alicePwd = await hashPassword('SecurePass123!');
    const alicePhone = '+10000000001';

    mockDb.users.set(aliceUserId, {
      id: aliceUserId,
      phone_number: alicePhone,
      phone_number_hash: hashPhoneNumber(alicePhone),
      phone_number_encrypted: encryptPhoneNumber(alicePhone),
      display_name: 'Alice E2E',
      password_hash: alicePwd.hash,
      password_salt: alicePwd.salt,
      status: 'active',
    });
    mockDb.devices.set(aliceDeviceId, {
      id: aliceDeviceId,
      user_id: aliceUserId,
      device_identifier: 'alice-phone-uuid',
      device_name: 'Alice Android',
      platform: 'android',
      push_token: 'fcm-token-alice-initial',
      is_active: true,
    });
    mockDb.sessions.set(aliceSessionId, {
      id: aliceSessionId,
      user_id: aliceUserId,
      device_id: aliceDeviceId,
      refresh_token_hash: 'hash-alice-123',
      is_revoked: false,
    });

    const bobPhone = '+10000000002';
    mockDb.users.set(bobUserId, {
      id: bobUserId,
      phone_number: bobPhone,
      phone_number_hash: hashPhoneNumber(bobPhone),
      phone_number_encrypted: encryptPhoneNumber(bobPhone),
      username: 'bob_e2e',
      display_name: 'Bob E2E',
      password_hash: alicePwd.hash,
      password_salt: alicePwd.salt,
      status: 'active',
    });
    mockDb.devices.set(bobDeviceId, {
      id: bobDeviceId,
      user_id: bobUserId,
      device_identifier: 'bob-phone-uuid',
      device_name: 'Bob iPhone',
      platform: 'ios',
      push_token: null,
      is_active: true,
    });
    mockDb.sessions.set(bobSessionId, {
      id: bobSessionId,
      user_id: bobUserId,
      device_id: bobDeviceId,
      refresh_token_hash: 'hash-bob-123',
      is_revoked: false,
    });

    // Seed conversation and members
    mockDb.conversations.set(testConversationId, {
      id: testConversationId,
      type: 'direct',
    });
    mockDb.conversation_members.push(
      { id: 'm-1', conversation_id: testConversationId, user_id: aliceUserId, scv_enabled: false, last_read_sequence_number: 0 },
      { id: 'm-2', conversation_id: testConversationId, user_id: bobUserId, scv_enabled: true, last_read_sequence_number: 0 }
    );

    aliceAccessToken = generateAccessToken({
      userId: aliceUserId,
      deviceId: aliceDeviceId,
      sessionId: aliceSessionId,
    });

    bobAccessToken = generateAccessToken({
      userId: bobUserId,
      deviceId: bobDeviceId,
      sessionId: bobSessionId,
    });
  });

  after(async () => {
    pool.query = originalQuery;
    pool.connect = originalConnect;
    await new Promise<void>((resolve) => server.close(() => resolve()));
  });

  // ============================================================================
  // 1. Health and Readiness Endpoints
  // ============================================================================
  describe('1. Health & System Readiness', () => {
    test('GET /health returns 200 with service info', async () => {
      const res = await fetch(`${baseUrl}/health`);
      assert.equal(res.status, 200);
      const json = await res.json() as { status: string; service: string };
      assert.equal(json.status, 'ok');
      assert.equal(json.service, 'VO Chat Backend');
    });

    test('GET /api/v1/health returns 200 under versioned prefix', async () => {
      const res = await fetch(`${baseUrl}/api/v1/health`);
      assert.equal(res.status, 200);
    });

    test('GET /ready returns database health check', async () => {
      const res = await fetch(`${baseUrl}/ready`);
      assert.equal(res.status, 200);
      const json = await res.json() as { status: string; checks: { database: { status: string } } };
      assert.equal(json.status, 'ready');
      assert.equal(json.checks.database.status, 'up');
    });
  });

  // ============================================================================
  // 2. Authentication & Authorization
  // ============================================================================
  describe('2. Authentication Flow & Protection', () => {
    test('POST /api/v1/auth/register fails without supabaseToken (CR-001)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          phoneNumber: '+10000000001',
          password: 'Password123!',
          device: {
            identifier: 'dup-device',
            name: 'Dup Device',
            platform: 'android',
          },
        }),
      });
      assert.equal(res.status, 422);
    });

    test('POST /api/v1/auth/check-phone prevents duplicate registration before OTP', async () => {
      const existingRes = await fetch(`${baseUrl}/api/v1/auth/check-phone`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ phoneNumber: '+10000000001' }),
      });
      assert.equal(existingRes.status, 200);
      const existingJson = await existingRes.json() as { data: { exists: boolean } };
      assert.equal(existingJson.data.exists, true);

      const newRes = await fetch(`${baseUrl}/api/v1/auth/check-phone`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ phoneNumber: '+10000009999' }),
      });
      assert.equal(newRes.status, 200);
      const newJson = await newRes.json() as { data: { exists: boolean } };
      assert.equal(newJson.data.exists, false);
    });

    test('POST /api/v1/auth/register rejects duplicate phone number with verified token', async () => {
      const res = await fetch(`${baseUrl}/api/v1/auth/register`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          phoneNumber: '+10000000001',
          password: 'Password123!',
          supabaseToken: 'mock-supabase-token-verified',
          device: {
            identifier: 'dup-device',
            name: 'Dup Device',
            platform: 'android',
          },
        }),
      });
      assert.equal(res.status, 409);
    });

    test('POST /api/v1/auth/login with valid credentials succeeds', async () => {
      const res = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          phoneNumber: '+10000000001',
          password: 'SecurePass123!',
          device: {
            identifier: 'alice-phone-uuid',
            name: 'Alice Android',
            platform: 'android',
          },
        }),
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: { tokens: { accessToken: string; refreshToken: string } } };
      assert.equal(json.success, true);
      assert.ok(json.data.tokens.accessToken);
      assert.ok(json.data.tokens.refreshToken);
    });

    test('POST /api/v1/auth/login with wrong password returns 401', async () => {
      const res = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          phoneNumber: '+10000000001',
          password: 'WrongPassword!',
          device: {
            identifier: 'alice-phone-uuid',
            name: 'Alice Android',
            platform: 'android',
          },
        }),
      });
      assert.equal(res.status, 401);
    });
  });

  // ============================================================================
  // 3. User Identity, Contact Discovery & Moderation
  // ============================================================================
  describe('3. Users, Contact Discovery & Moderation', () => {
    test('GET /api/v1/users/me returns authenticated user identity with decrypted phone (CR-002)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/me`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: { id: string; phoneNumber: string; displayName: string } };
      assert.equal(json.success, true);
      assert.equal(json.data.id, aliceUserId);
      assert.equal(json.data.displayName, 'Alice E2E');
      assert.equal(json.data.phoneNumber, '+10000000001');
    });

    test('GET /api/v1/users/search with exact phone returns matching profile (CR-004)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/search?phone=${encodeURIComponent('+10000000002')}`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: Array<{ id: string; displayName: string; phoneNumber: string }> };
      assert.equal(json.success, true);
      assert.equal(json.data.length, 1);
      assert.equal(json.data[0].displayName, 'Bob E2E');
      assert.equal(json.data[0].phoneNumber, '+10000000002');
    });

    test('GET /api/v1/users/search by display name or partial digits returns empty list (CR-004)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/search?query=Bob`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: Array<unknown> };
      assert.equal(json.success, true);
      assert.equal(json.data.length, 0); // Zero results per WhatsApp-style privacy criteria
    });

    test('POST /api/v1/users/block blocks contact (CR-006)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/block`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${aliceAccessToken}`,
        },
        body: JSON.stringify({ blockedId: bobUserId }),
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean };
      assert.equal(json.success, true);
    });

    test('GET /api/v1/users/blocked returns blocked list (CR-006)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/blocked`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: Array<{ id: string; displayName: string }> };
      assert.equal(json.success, true);
      assert.equal(json.data.length, 1);
      assert.equal(json.data[0].id, bobUserId);
    });

    test('POST /api/v1/users/unblock unblocks contact (CR-006)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/unblock`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${aliceAccessToken}`,
        },
        body: JSON.stringify({ blockedId: bobUserId }),
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean };
      assert.equal(json.success, true);
    });

    test('POST /api/v1/users/change-password updates password (CR-007)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/change-password`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${aliceAccessToken}`,
        },
        body: JSON.stringify({
          currentPassword: 'SecurePass123!',
          newPassword: 'BrandNewSecurePass456!',
        }),
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean };
      assert.equal(json.success, true);
    });

    test('POST /api/v1/users/change-phone updates phone with verified Supabase OTP (CR-007)', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/change-phone`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${aliceAccessToken}`,
        },
        body: JSON.stringify({
          newPhoneNumber: '+19998887777',
          supabaseToken: 'mock-supabase-token-verified',
        }),
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: { phoneNumber: string } };
      assert.equal(json.success, true);
      assert.equal(json.data.phoneNumber, '+19998887777');
    });
  });

  // ============================================================================
  // 4. Device Management & Push Tokens
  // ============================================================================
  describe('4. Devices & Push Token Lifecycle', () => {
    test('GET /api/v1/devices lists registered devices', async () => {
      const res = await fetch(`${baseUrl}/api/v1/devices`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: Array<{ id: string; name: string }> };
      assert.equal(json.success, true);
      assert.ok(json.data.length >= 1);
      assert.equal(json.data[0].id, aliceDeviceId);
    });

    test('PUT /api/v1/devices/:deviceId/push-token updates push token', async () => {
      const res = await fetch(`${baseUrl}/api/v1/devices/${aliceDeviceId}/push-token`, {
        method: 'PUT',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${aliceAccessToken}`,
        },
        body: JSON.stringify({ pushToken: 'new-rotated-fcm-token-777' }),
      });
      assert.equal(res.status, 200);
      assert.equal(mockDb.devices.get(aliceDeviceId)?.push_token, 'new-rotated-fcm-token-777');
    });

    test('DELETE /api/v1/devices/:deviceId/push-token unregisters push token', async () => {
      const res = await fetch(`${baseUrl}/api/v1/devices/${aliceDeviceId}/push-token`, {
        method: 'DELETE',
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      assert.equal(mockDb.devices.get(aliceDeviceId)?.push_token, null);
    });

    test('Second device logout marks device inactive so it is not shown as active', async () => {
      const loginRes = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          phoneNumber: '+19998887777',
          password: 'BrandNewSecurePass456!',
          device: {
            identifier: 'alice-second-tablet',
            name: 'Alice Tablet',
            platform: 'android',
          },
        }),
      });
      assert.equal(loginRes.status, 200);
      const loginJson = await loginRes.json() as {
        data: { device: { id: string }; tokens: { accessToken: string } };
      };
      const secondDeviceId = loginJson.data.device.id;
      const secondToken = loginJson.data.tokens.accessToken;

      // Both devices should appear before logout
      const beforeRes = await fetch(`${baseUrl}/api/v1/devices`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      const beforeJson = await beforeRes.json() as { data: Array<{ id: string }> };
      assert.ok(beforeJson.data.some((d) => d.id === secondDeviceId));

      // Logout from second device
      const logoutRes = await fetch(`${baseUrl}/api/v1/auth/logout`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${secondToken}` },
      });
      assert.equal(logoutRes.status, 200);

      // Second device must no longer appear as active
      const afterRes = await fetch(`${baseUrl}/api/v1/devices`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      const afterJson = await afterRes.json() as { data: Array<{ id: string }> };
      assert.equal(afterJson.data.some((d) => d.id === secondDeviceId), false);
    });
  });

  // ============================================================================
  // 5. Key Bundles & E2EE Public Key Distribution
  // ============================================================================
  describe('5. E2EE Key Bundles & OTPK Distribution', () => {
    test('POST /api/v1/key-bundles publishes prekey bundle with OTPKs', async () => {
      const res = await fetch(`${baseUrl}/api/v1/key-bundles`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${aliceAccessToken}`,
        },
        body: JSON.stringify({
          identityKey: 'alice_ik_b64',
          signedPrekeyId: 1,
          signedPrekey: 'alice_spk_b64',
          signedPrekeySignature: 'alice_sig_b64',
          oneTimePrekeys: [
            { keyId: 101, publicKey: 'alice_otpk_101' },
            { keyId: 102, publicKey: 'alice_otpk_102' },
          ],
        }),
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; oneTimeKeysCount: number };
      assert.equal(json.success, true);
      assert.equal(json.oneTimeKeysCount, 2);
    });

    test('GET /api/v1/key-bundles/count returns remaining unconsumed prekeys', async () => {
      const res = await fetch(`${baseUrl}/api/v1/key-bundles/count`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: { unconsumedCount: number } };
      assert.equal(json.data.unconsumedCount, 2);
    });

    test('Bob fetches Alice prekey bundle and claims OTPK 101', async () => {
      const res = await fetch(`${baseUrl}/api/v1/key-bundles/${aliceUserId}`, {
        headers: { Authorization: `Bearer ${bobAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: Array<{ deviceId: string; oneTimePrekey?: { keyId: number } }> };
      assert.equal(json.success, true);
      assert.equal(json.data[0].deviceId, aliceDeviceId);
      assert.equal(json.data[0].oneTimePrekey?.keyId, 101);
    });
  });

  // ============================================================================
  // 6. Messaging, SCV & Offline Synchronization
  // ============================================================================
  describe('6. Messaging & Offline Synchronization', () => {
    test('POST /api/v1/messages stores message and increments sequence monotonically', async () => {
      const res = await fetch(`${baseUrl}/api/v1/messages`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${aliceAccessToken}`,
        },
        body: JSON.stringify({
          id: 'msg-e2e-001',
          conversationId: testConversationId,
          payload: 'CiphertextEnvelope(Alice->Bob)',
          envelopeType: 'encrypted_text',
        }),
      });
      assert.equal(res.status, 201);
      const json = await res.json() as { success: boolean; data: { sequence_number: number } };
      assert.equal(json.success, true);
      assert.equal(json.data.sequence_number, 1);
    });

    test('GET /api/v1/messages/:conversationId returns conversation history', async () => {
      const res = await fetch(`${baseUrl}/api/v1/messages/${testConversationId}`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: Array<{ id: string }> };
      assert.equal(json.success, true);
      assert.equal(json.data.length, 1);
      assert.equal(json.data[0].id, 'msg-e2e-001');
    });

    test('GET /api/v1/messages/:conversationId/sync returns missed messages', async () => {
      // Seed a second message (sequence 2)
      mockDb.messages.push({
        id: 'msg-e2e-002',
        conversation_id: testConversationId,
        sender_id: bobUserId,
        sequence_number: 2,
        envelope_type: 'encrypted_text',
        payload: 'CiphertextEnvelope(Bob->Alice)',
        client_timestamp: new Date().toISOString(),
        server_timestamp: new Date().toISOString(),
        delivery_status: 'sent',
      });

      const res = await fetch(`${baseUrl}/api/v1/messages/${testConversationId}/sync?sinceSequence=1`, {
        headers: { Authorization: `Bearer ${aliceAccessToken}` },
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; data: Array<{ sequence_number: number }> };
      assert.equal(json.success, true);
      assert.equal(json.data.length, 1);
      assert.equal(json.data[0].sequence_number, 2);
    });

    test('PATCH /api/v1/conversations/:id/scv toggles SCV mode for member', async () => {
      const res = await fetch(`${baseUrl}/api/v1/conversations/${testConversationId}/scv`, {
        method: 'PATCH',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${aliceAccessToken}`,
        },
        body: JSON.stringify({ enabled: true }),
      });
      assert.equal(res.status, 200);
      const json = await res.json() as { success: boolean; scvEnabled: boolean };
      assert.equal(json.success, true);
      assert.equal(json.scvEnabled, true);
    });
  });

  // ============================================================================
  // 7. Notification Status & Delivery Inspection
  // ============================================================================
  describe('7. Notifications & Delivery Status', () => {
    test('GET /api/v1/notifications/status returns active notification service info', async () => {
      const res = await fetch(`${baseUrl}/api/v1/notifications/status`);
      assert.equal(res.status, 200);
      const json = await res.json() as { status: string; module: string; provider: string };
      assert.equal(json.status, 'active');
      assert.equal(json.module, 'notifications');
      assert.ok(json.provider);
    });

    test('GET /api/v1/delivery returns delivery module status', async () => {
      const res = await fetch(`${baseUrl}/api/v1/delivery`);
      assert.equal(res.status, 200);
      const json = await res.json() as { module: string };
      assert.equal(json.module, 'delivery');
    });
  });

  // ============================================================================
  // 8. Error Handling & Security Boundary Enforcement
  // ============================================================================
  describe('8. Security Hardening & Edge Cases', () => {
    test('Unauthenticated request to protected endpoint returns 401 Unauthorized', async () => {
      const res = await fetch(`${baseUrl}/api/v1/users/me`);
      assert.equal(res.status, 401);
    });

    test('Non-existent route returns 404 with structured JSON error', async () => {
      const res = await fetch(`${baseUrl}/api/v1/non-existent-endpoint-abc`);
      assert.equal(res.status, 404);
      const json = await res.json() as { error: { code: string } };
      assert.equal(json.error.code, 'NotFoundError');
    });

    test('Malformed JSON body returns 400 Bad Request', async () => {
      const res = await fetch(`${baseUrl}/api/v1/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: '{ malformed json',
      });
      assert.equal(res.status, 400);
    });
  });
});

