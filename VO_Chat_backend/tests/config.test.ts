import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import { validateEnv } from '../src/config/env.js';

describe('Environment Configuration Validation', () => {
  test('should validate defaults correctly', () => {
    const config = validateEnv({
      NODE_ENV: 'test',
    });

    assert.equal(config.NODE_ENV, 'test');
    assert.equal(config.PORT, 3000);
    assert.equal(config.API_PREFIX, '/api/v1');
    assert.equal(config.DB_PORT, 5432);
    assert.equal(config.DB_SSL, false);
  });

  test('should parse custom port and boolean ssl in production with strong secrets', () => {
    const config = validateEnv({
      NODE_ENV: 'production',
      PORT: '8080',
      DB_SSL: 'true',
      JWT_SECRET: 'prod-super-strong-jwt-secret-key-64-chars-minimum-entropy!',
      PHONE_ENCRYPTION_KEY: 'prod-super-strong-phone-aes-encryption-key-64-chars-entropy!',
      PHONE_HASH_PEPPER: 'prod-super-strong-phone-hmac-pepper-secret-64-chars-entropy!',
    });

    assert.equal(config.NODE_ENV, 'production');
    assert.equal(config.PORT, 8080);
    assert.equal(config.DB_SSL, true);
  });

  test('should reject default dev secrets and mock OTP flags in production', () => {
    assert.throws(() => {
      validateEnv({
        NODE_ENV: 'production',
      });
    }, /Environment configuration error/);

    assert.throws(() => {
      validateEnv({
        NODE_ENV: 'production',
        JWT_SECRET: 'prod-super-strong-jwt-secret-key-64-chars-minimum-entropy!',
        PHONE_ENCRYPTION_KEY: 'prod-super-strong-phone-aes-encryption-key-64-chars-entropy!',
        PHONE_HASH_PEPPER: 'prod-super-strong-phone-hmac-pepper-secret-64-chars-entropy!',
        ALLOW_DEV_MOCK_OTP: 'true',
      });
    }, /Environment configuration error/);
  });

  test('should reject invalid NODE_ENV', () => {
    assert.throws(() => {
      validateEnv({
        NODE_ENV: 'invalid_environment',
      });
    }, /Environment configuration error/);
  });
});
