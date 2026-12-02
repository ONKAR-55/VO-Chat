import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/app/app.js';
import { pool, closeDatabasePool } from '../src/database/index.js';
import { generateAccessToken } from '../src/common/auth/crypto.js';

describe('Phase 4 Key Bundles & E2EE Public Key Distribution', () => {
  let server: http.Server;
  let baseUrl: string;

  const userAliceId = '11111111-1111-4111-8111-111111111111';
  const deviceAliceId = '22222222-2222-4222-8222-222222222222';
  const sessionAliceId = '55555555-5555-4555-8555-555555555555';

  const userBobId = '33333333-3333-4333-8333-333333333333';
  const deviceBobId = '44444444-4444-4444-8444-444444444444';
  const sessionBobId = '66666666-6666-4666-8666-666666666666';

  let aliceToken: string;
  let bobToken: string;

  const originalQuery = pool.query.bind(pool);
  const originalConnect = pool.connect.bind(pool);

  // Mock state
  const mockBundles = new Map<string, any>();
  const mockOtpks: Array<{
    id: string;
    device_id: string;
    user_id: string;
    key_id: number;
    public_key: string;
    is_consumed: boolean;
  }> = [];

  before(async () => {
    // Install in-memory database mock for network independence
    // @ts-expect-error - mock override
    pool.query = async (text: string, params: unknown[] = []) => {
      const q = text.toLowerCase().replace(/\s+/g, ' ');

      // Sessions check for auth middleware
      if (q.includes('from sessions where id = $1')) {
        return { rows: [{ is_revoked: false }] } as any;
      }

      // Upsert device_key_bundles
      if (q.includes('insert into device_key_bundles')) {
        const [deviceId, userId, identityKey, signedPrekeyId, signedPrekey, signedPrekeySignature] = params;
        mockBundles.set(deviceId as string, {
          device_id: deviceId,
          user_id: userId,
          identity_key: identityKey,
          signed_prekey_id: signedPrekeyId,
          signed_prekey: signedPrekey,
          signed_prekey_signature: signedPrekeySignature,
        });
        return { rows: [] } as any;
      }

      // Insert one_time_prekeys
      if (q.includes('insert into one_time_prekeys')) {
        const [deviceId, userId, keyId, publicKey] = params;
        mockOtpks.push({
          id: `otpk-${Date.now()}-${Math.random()}`,
          device_id: deviceId as string,
          user_id: userId as string,
          key_id: Number(keyId),
          public_key: publicKey as string,
          is_consumed: false,
        });
        return { rows: [] } as any;
      }

      // Prekey count
      if (q.includes('count(*)') && q.includes('from one_time_prekeys where device_id = $1 and is_consumed = false')) {
        const deviceId = params[0] as string;
        const unconsumed = mockOtpks.filter((k) => k.device_id === deviceId && !k.is_consumed).length;
        return { rows: [{ count: String(unconsumed) }] } as any;
      }

      // Fetch user bundles
      if (q.includes('from device_key_bundles') && q.includes('where dkb.user_id = $1')) {
        const userId = params[0] as string;
        const bundles = Array.from(mockBundles.values()).filter((b) => b.user_id === userId);
        return { rows: bundles } as any;
      }

      // Claim & Mark OTPK consumed via atomic UPDATE
      if (q.includes('update one_time_prekeys') && q.includes('set is_consumed = true')) {
        const deviceId = params[0] as string;
        const available = mockOtpks.filter((k) => k.device_id === deviceId && !k.is_consumed);
        available.sort((a, b) => a.key_id - b.key_id);
        const claimed = available[0];
        if (claimed) {
          claimed.is_consumed = true;
          return { rows: [{ key_id: claimed.key_id, public_key: claimed.public_key }] } as any;
        }
        return { rows: [] } as any;
      }

      return { rows: [] } as any;
    };

    // @ts-expect-error - mock connect
    pool.connect = async () => ({
      query: pool.query,
      release: () => {},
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

    aliceToken = generateAccessToken({
      userId: userAliceId,
      deviceId: deviceAliceId,
      sessionId: sessionAliceId,
    });

    bobToken = generateAccessToken({
      userId: userBobId,
      deviceId: deviceBobId,
      sessionId: sessionBobId,
    });
  });

  after(async () => {
    pool.query = originalQuery;
    pool.connect = originalConnect;
    await new Promise<void>((resolve) => server.close(() => resolve()));
    await closeDatabasePool();
  });

  test('POST /api/v1/key-bundles requires authentication', async () => {
    const res = await fetch(`${baseUrl}/api/v1/key-bundles`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        identityKey: 'base64_id_key',
        signedPrekeyId: 1,
        signedPrekey: 'base64_signed_prekey',
        signedPrekeySignature: 'base64_sig',
        oneTimePrekeys: [{ keyId: 1, publicKey: 'base64_otpk_1' }],
      }),
    });
    assert.equal(res.status, 401);
  });

  test('Alice publishes her public key bundle with OTPKs', async () => {
    const res = await fetch(`${baseUrl}/api/v1/key-bundles`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${aliceToken}`,
      },
      body: JSON.stringify({
        identityKey: 'alice_identity_public_key_base64',
        signedPrekeyId: 1,
        signedPrekey: 'alice_signed_prekey_base64',
        signedPrekeySignature: 'alice_spk_sig_base64',
        oneTimePrekeys: [
          { keyId: 101, publicKey: 'alice_otpk_101_base64' },
          { keyId: 102, publicKey: 'alice_otpk_102_base64' },
        ],
      }),
    });

    assert.equal(res.status, 200);
    const body = (await res.json()) as { success: boolean; oneTimeKeysCount: number };
    assert.equal(body.success, true);
    assert.equal(body.oneTimeKeysCount, 2);
  });

  test('Alice checks her unconsumed prekey count', async () => {
    const res = await fetch(`${baseUrl}/api/v1/key-bundles/count`, {
      headers: { Authorization: `Bearer ${aliceToken}` },
    });

    assert.equal(res.status, 200);
    const body = (await res.json()) as { success: boolean; data: { unconsumedCount: number } };
    assert.equal(body.success, true);
    assert.equal(body.data.unconsumedCount, 2);
  });

  test('Bob fetches Alice key bundle to establish session (claims OTPK 101)', async () => {
    const res = await fetch(`${baseUrl}/api/v1/key-bundles/${userAliceId}`, {
      headers: { Authorization: `Bearer ${bobToken}` },
    });

    assert.equal(res.status, 200);
    const body = (await res.json()) as {
      success: boolean;
      data: Array<{
        deviceId: string;
        identityKey: string;
        signedPrekey: string;
        oneTimePrekey?: { keyId: number; publicKey: string };
      }>;
    };

    assert.equal(body.success, true);
    assert.equal(body.data.length, 1);
    const bundle = body.data[0];
    assert.equal(bundle.deviceId, deviceAliceId);
    assert.equal(bundle.identityKey, 'alice_identity_public_key_base64');
    assert.equal(bundle.oneTimePrekey?.keyId, 101);
  });

  test('Subsequent fetch claims the next available OTPK (102)', async () => {
    const res = await fetch(`${baseUrl}/api/v1/key-bundles/${userAliceId}`, {
      headers: { Authorization: `Bearer ${bobToken}` },
    });

    assert.equal(res.status, 200);
    const body = (await res.json()) as {
      data: Array<{ oneTimePrekey?: { keyId: number } }>;
    };
    assert.equal(body.data[0].oneTimePrekey?.keyId, 102);

    // Count should now be 0
    const countRes = await fetch(`${baseUrl}/api/v1/key-bundles/count`, {
      headers: { Authorization: `Bearer ${aliceToken}` },
    });
    const countBody = (await countRes.json()) as { data: { unconsumedCount: number } };
    assert.equal(countBody.data.unconsumedCount, 0);
  });

  test('Alice replenishes her one-time prekeys', async () => {
    const res = await fetch(`${baseUrl}/api/v1/key-bundles/replenish`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${aliceToken}`,
      },
      body: JSON.stringify({
        oneTimePrekeys: [
          { keyId: 103, publicKey: 'alice_otpk_103_base64' },
          { keyId: 104, publicKey: 'alice_otpk_104_base64' },
        ],
      }),
    });

    assert.equal(res.status, 200);
    const body = (await res.json()) as { success: boolean; remainingUnconsumedCount: number };
    assert.equal(body.success, true);
    assert.equal(body.remainingUnconsumedCount, 2);
  });
});
