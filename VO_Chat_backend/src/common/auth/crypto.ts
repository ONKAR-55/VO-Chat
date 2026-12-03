import crypto from 'node:crypto';
import { env } from '../../config/index.js';
import { UnauthorizedError } from '../errors/index.js';

export interface TokenPayload {
  userId: string;
  deviceId: string;
  sessionId: string;
  iat?: number;
  exp?: number;
}

/**
 * Modern password hashing using Node crypto.scrypt
 */
export async function hashPassword(password: string): Promise<{ hash: string; salt: string }> {
  const salt = crypto.randomBytes(16).toString('hex');
  return new Promise((resolve, reject) => {
    crypto.scrypt(password, salt, 64, (err, derivedKey) => {
      if (err) return reject(err);
      resolve({
        hash: derivedKey.toString('hex'),
        salt,
      });
    });
  });
}

/**
 * Timing-safe password verification
 */
export async function verifyPassword(password: string, hash: string, salt: string): Promise<boolean> {
  return new Promise((resolve, reject) => {
    crypto.scrypt(password, salt, 64, (err, derivedKey) => {
      if (err) return reject(err);
      const hashBuffer = Buffer.from(hash, 'hex');
      if (derivedKey.length !== hashBuffer.length) {
        return resolve(false);
      }
      resolve(crypto.timingSafeEqual(derivedKey, hashBuffer));
    });
  });
}

/**
 * Generate a cryptographically random refresh token
 */
export function generateRefreshToken(): string {
  return crypto.randomBytes(40).toString('hex');
}

/**
 * Hash refresh token using SHA-256 before database storage
 */
export function hashRefreshToken(token: string): string {
  return crypto.createHash('sha256').update(token).digest('hex');
}

/**
 * Generates an HMAC-SHA256 JWT access token
 */
export function generateAccessToken(payload: Omit<TokenPayload, 'iat' | 'exp'>): string {
  const header = { alg: 'HS256', typ: 'JWT' };
  const now = Math.floor(Date.now() / 1000);
  const fullPayload: TokenPayload = {
    ...payload,
    iat: now,
    exp: now + env.ACCESS_TOKEN_EXPIRY_SECONDS,
  };

  const encodedHeader = Buffer.from(JSON.stringify(header)).toString('base64url');
  const encodedPayload = Buffer.from(JSON.stringify(fullPayload)).toString('base64url');
  const data = `${encodedHeader}.${encodedPayload}`;

  const signature = crypto
    .createHmac('sha256', env.JWT_SECRET)
    .update(data)
    .digest('base64url');

  return `${data}.${signature}`;
}

/**
 * Verifies an HMAC-SHA256 JWT access token
 */
export function verifyAccessToken(token: string): TokenPayload {
  const parts = token.split('.');
  if (parts.length !== 3) {
    throw new UnauthorizedError('Invalid token format');
  }

  const [headerB64, payloadB64, signatureB64] = parts;
  const data = `${headerB64}.${payloadB64}`;

  const expectedSignature = crypto
    .createHmac('sha256', env.JWT_SECRET)
    .update(data)
    .digest('base64url');

  const sigBuffer = Buffer.from(signatureB64);
  const expectedSigBuffer = Buffer.from(expectedSignature);

  if (
    sigBuffer.length !== expectedSigBuffer.length ||
    !crypto.timingSafeEqual(sigBuffer, expectedSigBuffer)
  ) {
    throw new UnauthorizedError('Invalid token signature');
  }

  try {
    const payload = JSON.parse(Buffer.from(payloadB64, 'base64url').toString('utf8')) as TokenPayload;
    const now = Math.floor(Date.now() / 1000);

    if (payload.exp && payload.exp < now) {
      throw new UnauthorizedError('Token has expired');
    }

    return payload;
  } catch (err) {
    if (err instanceof UnauthorizedError) throw err;
    throw new UnauthorizedError('Invalid token payload');
  }
}

/**
 * Normalizes phone numbers to strict E.164 standard (+<country_code><digits>)
 */
export function normalizePhoneNumber(phone: string): string {
  if (!phone) return '';
  let cleaned = phone.trim().replace(/[\s\-\(\)\.]/g, '');
  if (cleaned.startsWith('00')) {
    cleaned = `+${cleaned.substring(2)}`;
  } else if (!cleaned.startsWith('+')) {
    cleaned = `+${cleaned}`;
  }
  return cleaned;
}

/**
 * Deterministic HMAC-SHA256 peppered hash for fast O(1) indexed database lookups (CR-002)
 */
export function hashPhoneNumber(phone: string): string {
  const normalized = normalizePhoneNumber(phone);
  return crypto
    .createHmac('sha256', env.PHONE_HASH_PEPPER)
    .update(normalized)
    .digest('hex');
}

/**
 * Derives a 32-byte AES key from the configured server pepper/key
 */
function getPhoneAesKey(): Buffer {
  return crypto.createHash('sha256').update(env.PHONE_ENCRYPTION_KEY).digest();
}

/**
 * Encrypts phone number with AES-256-GCM before database storage (CR-002)
 * Output format: ivHex:authTagHex:ciphertextHex
 */
export function encryptPhoneNumber(phone: string): string {
  const normalized = normalizePhoneNumber(phone);
  const iv = crypto.randomBytes(12);
  const key = getPhoneAesKey();
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);

  let encrypted = cipher.update(normalized, 'utf8', 'hex');
  encrypted += cipher.final('hex');
  const tag = cipher.getAuthTag();

  return `${iv.toString('hex')}:${tag.toString('hex')}:${encrypted}`;
}

/**
 * Decrypts AES-256-GCM encrypted phone number for user profile view (CR-002)
 */
export function decryptPhoneNumber(encryptedPayload: string | null | undefined): string {
  if (!encryptedPayload) return '';
  // Graceful fallback if encountering legacy unencrypted values in dev/test
  if (!encryptedPayload.includes(':')) {
    return encryptedPayload;
  }

  const parts = encryptedPayload.split(':');
  if (parts.length !== 3) {
    return encryptedPayload;
  }

  try {
    const [ivHex, tagHex, cipherHex] = parts;
    const iv = Buffer.from(ivHex, 'hex');
    const tag = Buffer.from(tagHex, 'hex');
    const key = getPhoneAesKey();
    const decipher = crypto.createDecipheriv('aes-256-gcm', key, iv);
    decipher.setAuthTag(tag);

    let decrypted = decipher.update(cipherHex, 'hex', 'utf8');
    decrypted += decipher.final('utf8');
    return decrypted;
  } catch {
    // Fail closed if auth tag or key verification fails rather than exposing raw ciphertext
    return '';
  }
}

export interface VerifySupabaseTokenOptions {
  nodeEnv?: string;
  allowDevMockOtp?: boolean;
  supabaseJwtSecret?: string;
  supabaseUrl?: string;
  supabaseApiKey?: string;
}

// Single-use OTP token replay protection (cleared automatically on expiry window)
const consumedOtpTokens = new Map<string, number>();

function consumeOtpTokenId(tokenKey: string, expUnixSec: number): void {
  const now = Math.floor(Date.now() / 1000);
  if (consumedOtpTokens.size > 10000) {
    for (const [k, exp] of consumedOtpTokens.entries()) {
      if (exp < now) consumedOtpTokens.delete(k);
    }
  }
  if (consumedOtpTokens.has(tokenKey)) {
    throw new UnauthorizedError('OTP verification token has already been used');
  }
  consumedOtpTokens.set(tokenKey, expUnixSec);
}

/**
 * Generates a short-lived, single-use server-signed proof token after the backend
 * directly verifies a 6-digit SMS OTP with Supabase Auth.
 */
export function generateVerifiedPhoneProofToken(phone: string): string {
  const now = Math.floor(Date.now() / 1000);
  const header = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'VO_OTP_PROOF' })).toString('base64url');
  const payload = Buffer.from(
    JSON.stringify({
      purpose: 'phone_otp_verified',
      phoneHash: hashPhoneNumber(phone),
      jti: crypto.randomUUID(),
      iat: now,
      exp: now + 600, // 10 minutes
    })
  ).toString('base64url');
  const data = `${header}.${payload}`;
  const sig = crypto.createHmac('sha256', env.JWT_SECRET).update(data).digest('base64url');
  return `${data}.${sig}`;
}

function verifyServerPhoneProofToken(token: string, normalizedExpected: string): boolean | null {
  const parts = token.split('.');
  if (parts.length !== 3) return null;

  let header: { alg?: string; typ?: string } = {};
  try {
    header = JSON.parse(Buffer.from(parts[0], 'base64url').toString('utf8')) as { alg?: string; typ?: string };
  } catch {
    return null;
  }

  if (header.typ !== 'VO_OTP_PROOF' || header.alg !== 'HS256') {
    return null;
  }

  const data = `${parts[0]}.${parts[1]}`;
  const expectedSig = crypto.createHmac('sha256', env.JWT_SECRET).update(data).digest('base64url');
  const sigBuf = Buffer.from(parts[2]);
  const expectedBuf = Buffer.from(expectedSig);
  if (sigBuf.length !== expectedBuf.length || !crypto.timingSafeEqual(sigBuf, expectedBuf)) {
    throw new UnauthorizedError('Invalid server OTP proof signature');
  }

  const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8')) as {
    purpose?: string;
    phoneHash?: string;
    jti?: string;
    exp?: number;
  };

  const now = Math.floor(Date.now() / 1000);
  if (
    payload.purpose !== 'phone_otp_verified' ||
    typeof payload.exp !== 'number' ||
    payload.exp < now ||
    !payload.jti
  ) {
    throw new UnauthorizedError('OTP verification proof has expired or is invalid');
  }

  if (payload.phoneHash !== hashPhoneNumber(normalizedExpected)) {
    throw new UnauthorizedError('Phone number does not match verified OTP proof');
  }

  consumeOtpTokenId(`proof:${payload.jti}`, payload.exp);
  return true;
}

/**
 * Verifies Supabase Phone OTP Session Token or Server OTP Proof Token (CR-001).
 * - Rejects mock/test tokens in production.
 * - Rejects unverified JWT payloads, missing exp, or unconfirmed user_metadata phones.
 * - Enforces single-use replay protection.
 */
export async function verifySupabasePhoneToken(
  token: string | undefined,
  expectedPhone: string,
  options?: VerifySupabaseTokenOptions
): Promise<boolean> {
  if (!token) {
    throw new UnauthorizedError('Supabase phone verification token is required');
  }

  const normalizedExpected = normalizePhoneNumber(expectedPhone);
  const nodeEnv = options?.nodeEnv ?? env.NODE_ENV;
  const allowDevMockOtp = options?.allowDevMockOtp ?? env.ALLOW_DEV_MOCK_OTP;
  const jwtSecret = options?.supabaseJwtSecret ?? env.SUPABASE_JWT_SECRET;
  const supabaseUrl = options?.supabaseUrl ?? env.SUPABASE_URL;
  const apiKey = options?.supabaseApiKey ?? env.SUPABASE_ANON_KEY ?? env.SUPABASE_PUBLISHABLE_KEY;

  // 0. Check server-issued single-use OTP proof token first
  const serverProof = verifyServerPhoneProofToken(token, normalizedExpected);
  if (serverProof === true) {
    return true;
  }

  // 1. Mock/Test mode support ONLY in test environment (or explicitly enabled in dev)
  const isMockAllowed = nodeEnv === 'test' || (nodeEnv === 'development' && allowDevMockOtp);
  if (
    isMockAllowed &&
    (token.startsWith('mock-supabase-') || token.startsWith('test-jwt-') || token === 'valid-supabase-token')
  ) {
    return true;
  }

  // 2. Cryptographically verify HS256 Supabase JWT when SUPABASE_JWT_SECRET is configured
  const parts = token.split('.');
  if (jwtSecret && parts.length === 3) {
    const [headerB64, payloadB64, signatureB64] = parts;
    let header: { alg?: string } = {};
    try {
      header = JSON.parse(Buffer.from(headerB64, 'base64url').toString('utf8')) as { alg?: string };
    } catch {
      throw new UnauthorizedError('Malformed Supabase verification token header');
    }

    if (header.alg === 'HS256') {
      const data = `${headerB64}.${payloadB64}`;
      const expectedSig = crypto
        .createHmac('sha256', jwtSecret)
        .update(data)
        .digest('base64url');

      const sigBuf = Buffer.from(signatureB64);
      const expectedBuf = Buffer.from(expectedSig);
      if (sigBuf.length !== expectedBuf.length || !crypto.timingSafeEqual(sigBuf, expectedBuf)) {
        throw new UnauthorizedError('Invalid Supabase verification token signature');
      }

      let payload: {
        phone?: string;
        role?: string;
        exp?: number;
        jti?: string;
      };
      try {
        payload = JSON.parse(Buffer.from(payloadB64, 'base64url').toString('utf8')) as {
          phone?: string;
          role?: string;
          exp?: number;
          jti?: string;
        };
      } catch {
        throw new UnauthorizedError('Invalid Supabase verification token payload');
      }

      const now = Math.floor(Date.now() / 1000);
      if (typeof payload.exp !== 'number' || payload.exp < now) {
        throw new UnauthorizedError('Supabase phone verification session has expired');
      }

      if (payload.role && payload.role !== 'authenticated') {
        throw new UnauthorizedError('Supabase token is not an authenticated session');
      }

      // Only trust top-level verified phone claim (never user_metadata)
      const claimPhone = normalizePhoneNumber(payload.phone || '');
      if (claimPhone && claimPhone === normalizedExpected) {
        const replayKey = payload.jti ? `jti:${payload.jti}` : `tok:${hashRefreshToken(token)}`;
        consumeOtpTokenId(replayKey, payload.exp);
        return true;
      }

      throw new UnauthorizedError('Phone number does not match verified Supabase session claim');
    }
  }

  // 3. Authoritative verification with Supabase Auth API (handles ES256/RS256 & live confirmation)
  if (supabaseUrl && apiKey) {
    try {
      const response = await fetch(`${supabaseUrl}/auth/v1/user`, {
        headers: {
          Authorization: `Bearer ${token}`,
          apikey: apiKey,
        },
      });

      if (response.ok) {
        const userData = (await response.json()) as {
          phone?: string;
          phone_confirmed_at?: string | null;
        };
        if (
          userData.phone &&
          userData.phone_confirmed_at &&
          normalizePhoneNumber(userData.phone) === normalizedExpected
        ) {
          consumeOtpTokenId(`tok:${hashRefreshToken(token)}`, Math.floor(Date.now() / 1000) + 900);
          return true;
        }
      }
    } catch {
      // Fall through to unauthorized rejection
    }
  }

  throw new UnauthorizedError('Phone number does not match a verified Supabase session');
}
