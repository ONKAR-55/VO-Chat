import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import {
  hashPassword,
  verifyPassword,
  generateAccessToken,
  verifyAccessToken,
  generateRefreshToken,
  hashRefreshToken,
} from '../src/common/auth/crypto.js';
import { UnauthorizedError } from '../src/common/errors/index.js';

describe('Authentication Cryptography Utilities', () => {
  test('should hash and verify password correctly', async () => {
    const password = 'CorrectHorseBatteryStaple123!';
    const { hash, salt } = await hashPassword(password);

    assert.ok(hash);
    assert.ok(salt);
    assert.equal(typeof hash, 'string');

    const isValid = await verifyPassword(password, hash, salt);
    assert.equal(isValid, true);

    const isInvalid = await verifyPassword('WrongPassword123!', hash, salt);
    assert.equal(isInvalid, false);
  });

  test('should generate and verify JWT access token', () => {
    const payload = {
      userId: '11111111-1111-1111-1111-111111111111',
      deviceId: '22222222-2222-2222-2222-222222222222',
      sessionId: '33333333-3333-3333-3333-333333333333',
    };

    const token = generateAccessToken(payload);
    assert.ok(token);

    const verified = verifyAccessToken(token);
    assert.equal(verified.userId, payload.userId);
    assert.equal(verified.deviceId, payload.deviceId);
    assert.equal(verified.sessionId, payload.sessionId);
    assert.ok(typeof verified.exp === 'number');
  });

  test('should reject tampered JWT token', () => {
    const token = generateAccessToken({
      userId: '11111111-1111-1111-1111-111111111111',
      deviceId: '22222222-2222-2222-2222-222222222222',
      sessionId: '33333333-3333-3333-3333-333333333333',
    });

    const parts = token.split('.');
    // Tamper with payload
    const tampered = `${parts[0]}.${parts[1]}xyz.${parts[2]}`;

    assert.throws(() => {
      verifyAccessToken(tampered);
    }, UnauthorizedError);
  });

  test('should generate random refresh token and compute sha256 hash', () => {
    const token1 = generateRefreshToken();
    const token2 = generateRefreshToken();
    assert.notEqual(token1, token2);

    const hash1 = hashRefreshToken(token1);
    const hash2 = hashRefreshToken(token1);
    assert.equal(hash1, hash2);
    assert.equal(hash1.length, 64);
  });
});
