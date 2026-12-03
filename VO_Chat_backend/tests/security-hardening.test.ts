import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import {
  verifySupabasePhoneToken,
  generateVerifiedPhoneProofToken,
  encryptPhoneNumber,
  decryptPhoneNumber,
} from '../src/common/auth/crypto.js';
import { UnauthorizedError } from '../src/common/errors/index.js';

function createSignedSupabaseJwt(
  payload: Record<string, unknown>,
  secret: string
): string {
  const header = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'JWT' })).toString('base64url');
  const body = Buffer.from(JSON.stringify(payload)).toString('base64url');
  const data = `${header}.${body}`;
  const sig = crypto.createHmac('sha256', secret).update(data).digest('base64url');
  return `${data}.${sig}`;
}

describe('Phase 7 Security Hardening Verification', () => {
  const testSecret = 'test-supabase-jwt-signing-secret-32-chars-minimum';

  test('production mode rejects mock/test Supabase tokens', async () => {
    for (const mockToken of ['mock-supabase-token-verified', 'test-jwt-abc', 'valid-supabase-token']) {
      await assert.rejects(
        () =>
          verifySupabasePhoneToken(mockToken, '+919876543210', {
            nodeEnv: 'production',
            allowDevMockOtp: false,
            supabaseJwtSecret: testSecret,
          }),
        UnauthorizedError
      );
    }
  });

  test('rejects forged/unsigned JWTs even when payload phone matches', async () => {
    const forged = createSignedSupabaseJwt(
      { phone: '+919876543210', exp: Math.floor(Date.now() / 1000) + 300 },
      'wrong-attacker-signing-secret-0000'
    );

    await assert.rejects(
      () =>
        verifySupabasePhoneToken(forged, '+919876543210', {
          nodeEnv: 'production',
          allowDevMockOtp: false,
          supabaseJwtSecret: testSecret,
        }),
      UnauthorizedError
    );

    // Unsigned alg:none attack
    const header = Buffer.from(JSON.stringify({ alg: 'none', typ: 'JWT' })).toString('base64url');
    const body = Buffer.from(
      JSON.stringify({ phone: '+919876543210', exp: Math.floor(Date.now() / 1000) + 300 })
    ).toString('base64url');
    await assert.rejects(
      () =>
        verifySupabasePhoneToken(`${header}.${body}.`, '+919876543210', {
          nodeEnv: 'production',
          allowDevMockOtp: false,
          supabaseJwtSecret: testSecret,
        }),
      UnauthorizedError
    );
  });

  test('accepts validly signed Supabase HS256 JWT with matching phone and rejects mismatched phone', async () => {
    const validJwt = createSignedSupabaseJwt(
      { phone: '+919876543210', exp: Math.floor(Date.now() / 1000) + 300 },
      testSecret
    );

    const ok = await verifySupabasePhoneToken(validJwt, '+91 98765-43210', {
      nodeEnv: 'production',
      allowDevMockOtp: false,
      supabaseJwtSecret: testSecret,
    });
    assert.equal(ok, true);

    await assert.rejects(
      () =>
        verifySupabasePhoneToken(validJwt, '+919999999999', {
          nodeEnv: 'production',
          allowDevMockOtp: false,
          supabaseJwtSecret: testSecret,
        }),
      UnauthorizedError
    );
  });

  test('rejects expired Supabase JWTs', async () => {
    const expiredJwt = createSignedSupabaseJwt(
      { phone: '+919876543210', exp: Math.floor(Date.now() / 1000) - 60 },
      testSecret
    );

    await assert.rejects(
      () =>
        verifySupabasePhoneToken(expiredJwt, '+919876543210', {
          nodeEnv: 'production',
          allowDevMockOtp: false,
          supabaseJwtSecret: testSecret,
        }),
      UnauthorizedError
    );
  });

  test('decryptPhoneNumber fails closed on tampered AES-256-GCM ciphertext', () => {
    const encrypted = encryptPhoneNumber('+919876543210');
    assert.equal(decryptPhoneNumber(encrypted), '+919876543210');

    const parts = encrypted.split(':');
    const tampered = `${parts[0]}:${parts[1]}:${'f'.repeat(parts[2].length)}`;
    assert.equal(decryptPhoneNumber(tampered), '');
  });

  test('rejects JWT with only user_metadata.phone or missing exp', async () => {
    const metaOnlyJwt = createSignedSupabaseJwt(
      { user_metadata: { phone: '+919876543210' }, role: 'authenticated', exp: Math.floor(Date.now() / 1000) + 300 },
      testSecret
    );
    await assert.rejects(
      () =>
        verifySupabasePhoneToken(metaOnlyJwt, '+919876543210', {
          nodeEnv: 'production',
          allowDevMockOtp: false,
          supabaseJwtSecret: testSecret,
        }),
      UnauthorizedError
    );

    const noExpJwt = createSignedSupabaseJwt(
      { phone: '+919876543210', role: 'authenticated' },
      testSecret
    );
    await assert.rejects(
      () =>
        verifySupabasePhoneToken(noExpJwt, '+919876543210', {
          nodeEnv: 'production',
          allowDevMockOtp: false,
          supabaseJwtSecret: testSecret,
        }),
      UnauthorizedError
    );
  });

  test('server-signed OTP proof token is verified and single-use against replay', async () => {
    const proof = generateVerifiedPhoneProofToken('+919876543210');
    const firstUse = await verifySupabasePhoneToken(proof, '+919876543210', {
      nodeEnv: 'production',
      allowDevMockOtp: false,
    });
    assert.equal(firstUse, true);

    // Replay with the same proof token must fail
    await assert.rejects(
      () =>
        verifySupabasePhoneToken(proof, '+919876543210', {
          nodeEnv: 'production',
          allowDevMockOtp: false,
        }),
      UnauthorizedError
    );
  });
});
