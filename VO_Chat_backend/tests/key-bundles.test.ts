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

  before(async () => {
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

    // Seed test users & devices
    await pool.query(
      `INSERT INTO users (id, phone_number, display_name)
       VALUES ($1, '+1000000001', 'Alice E2EE'), ($2, '+1000000002', 'Bob E2EE')
       ON CONFLICT (id) DO NOTHING;`,
      [userAliceId, userBobId]
    );

    await pool.query(
      `INSERT INTO devices (id, user_id, device_name, platform, is_active)
       VALUES ($1, $2, 'Alice Phone', 'android', TRUE), ($3, $4, 'Bob Phone', 'ios', TRUE)
       ON CONFLICT (id) DO NOTHING;`,
      [deviceAliceId, userAliceId, deviceBobId, userBobId]
    );

    await pool.query(
      `INSERT INTO sessions (id, user_id, device_id, refresh_token_hash, expires_at, is_revoked)
       VALUES ($1, $2, $3, 'hash_alice_123', NOW() + INTERVAL '1 day', FALSE),
              ($4, $5, $6, 'hash_bob_123', NOW() + INTERVAL '1 day', FALSE)
       ON CONFLICT (id) DO NOTHING;`,
      [sessionAliceId, userAliceId, deviceAliceId, sessionBobId, userBobId, deviceBobId]
    );
  });

  after(async () => {
    // Cleanup test data
    await pool.query('DELETE FROM one_time_prekeys WHERE user_id IN ($1, $2);', [userAliceId, userBobId]);
    await pool.query('DELETE FROM device_key_bundles WHERE user_id IN ($1, $2);', [userAliceId, userBobId]);
    await pool.query('DELETE FROM sessions WHERE id IN ($1, $2);', [sessionAliceId, sessionBobId]);
    await pool.query('DELETE FROM devices WHERE id IN ($1, $2);', [deviceAliceId, deviceBobId]);
    await pool.query('DELETE FROM users WHERE id IN ($1, $2);', [userAliceId, userBobId]);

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
