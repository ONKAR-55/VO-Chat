import { pool, withTransaction } from '../../database/index.js';
import {
  hashPassword,
  verifyPassword,
  generateRefreshToken,
  hashRefreshToken,
  generateAccessToken,
  normalizePhoneNumber,
  hashPhoneNumber,
  encryptPhoneNumber,
  decryptPhoneNumber,
  verifySupabasePhoneToken,
} from '../../common/auth/crypto.js';
import { ConflictError, UnauthorizedError, NotFoundError } from '../../common/errors/index.js';
import { env } from '../../config/index.js';
import { RegisterInput, LoginInput } from './auth.schemas.js';

export interface AuthResult {
  user: {
    id: string;
    phoneNumber: string;
    displayName: string | null;
  };
  device: {
    id: string;
    identifier: string;
    name: string;
    platform: string;
  };
  tokens: {
    accessToken: string;
    refreshToken: string;
    expiresIn: number;
  };
}

export class AuthService {
  async register(input: RegisterInput, ipAddress?: string, userAgent?: string): Promise<AuthResult> {
    // CR-001: Enforce server-side Supabase Phone OTP verification
    await verifySupabasePhoneToken(input.supabaseToken, input.phoneNumber);

    const normalizedPhone = normalizePhoneNumber(input.phoneNumber);
    const phoneHash = hashPhoneNumber(normalizedPhone);
    const phoneEncrypted = encryptPhoneNumber(normalizedPhone);

    // CR-002: Query by deterministic HMAC-SHA256 hash or fallback during migration
    const existing = await pool.query(
      'SELECT id FROM users WHERE phone_number_hash = $1 OR phone_number = $2;',
      [phoneHash, normalizedPhone]
    );

    if (existing.rows.length > 0) {
      throw new ConflictError('An account with this phone number already exists');
    }

    const { hash, salt } = await hashPassword(input.password);

    return withTransaction(async (client) => {
      // Create user with encrypted phone and deterministic hash (CR-002)
      const userRes = await client.query<{ id: string; phone_number_encrypted: string; display_name: string | null }>(
        `INSERT INTO users (phone_number_encrypted, phone_number_hash, password_hash, password_salt, display_name)
         VALUES ($1, $2, $3, $4, $5)
         RETURNING id, phone_number_encrypted, display_name;`,
        [phoneEncrypted, phoneHash, hash, salt, input.displayName ?? null]
      );
      const user = userRes.rows[0];

      // Upsert device
      const deviceRes = await client.query<{ id: string; device_identifier: string; device_name: string; platform: string }>(
        `INSERT INTO devices (user_id, device_identifier, device_name, platform, push_token, is_active, last_seen_at)
         VALUES ($1, $2, $3, $4, $5, TRUE, NOW())
         ON CONFLICT (user_id, device_identifier)
         DO UPDATE SET device_name = EXCLUDED.device_name, platform = EXCLUDED.platform, push_token = EXCLUDED.push_token, is_active = TRUE, last_seen_at = NOW()
         RETURNING id, device_identifier, device_name, platform;`,
        [user.id, input.device.identifier, input.device.name, input.device.platform, input.device.pushToken ?? null]
      );
      const device = deviceRes.rows[0];

      // Create session
      const rawRefreshToken = generateRefreshToken();
      const refreshTokenHash = hashRefreshToken(rawRefreshToken);
      const expiresAt = new Date(Date.now() + env.REFRESH_TOKEN_EXPIRY_DAYS * 24 * 60 * 60 * 1000);

      const sessionRes = await client.query<{ id: string }>(
        `INSERT INTO sessions (user_id, device_id, refresh_token_hash, user_agent, ip_address, expires_at)
         VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING id;`,
        [user.id, device.id, refreshTokenHash, userAgent ?? null, ipAddress ?? null, expiresAt]
      );
      const session = sessionRes.rows[0];

      const accessToken = generateAccessToken({
        userId: user.id,
        deviceId: device.id,
        sessionId: session.id,
      });

      return {
        user: {
          id: user.id,
          phoneNumber: normalizedPhone,
          displayName: user.display_name,
        },
        device: {
          id: device.id,
          identifier: device.device_identifier,
          name: device.device_name,
          platform: device.platform,
        },
        tokens: {
          accessToken,
          refreshToken: rawRefreshToken,
          expiresIn: env.ACCESS_TOKEN_EXPIRY_SECONDS,
        },
      };
    });
  }

  async login(input: LoginInput, ipAddress?: string, userAgent?: string): Promise<AuthResult> {
    const normalizedPhone = normalizePhoneNumber(input.phoneNumber);
    const phoneHash = hashPhoneNumber(normalizedPhone);

    const userRes = await pool.query<{
      id: string;
      phone_number_encrypted: string | null;
      phone_number: string | null;
      password_hash: string;
      password_salt: string;
      display_name: string | null;
      status: string;
    }>(
      `SELECT id, phone_number_encrypted, phone_number, password_hash, password_salt, display_name, status
       FROM users
       WHERE phone_number_hash = $1 OR phone_number = $2;`,
      [phoneHash, normalizedPhone]
    );

    if (userRes.rows.length === 0) {
      throw new UnauthorizedError('Invalid phone number or credentials');
    }

    const user = userRes.rows[0];

    if (user.status !== 'active') {
      throw new UnauthorizedError('Account is inactive or suspended');
    }

    const isValid = await verifyPassword(input.password, user.password_hash, user.password_salt);
    if (!isValid) {
      throw new UnauthorizedError('Invalid phone number or credentials');
    }

    const decryptedPhone = user.phone_number_encrypted
      ? decryptPhoneNumber(user.phone_number_encrypted)
      : (user.phone_number || normalizedPhone);

    return withTransaction(async (client) => {
      // Upsert device
      const deviceRes = await client.query<{ id: string; device_identifier: string; device_name: string; platform: string }>(
        `INSERT INTO devices (user_id, device_identifier, device_name, platform, push_token, is_active, last_seen_at)
         VALUES ($1, $2, $3, $4, $5, TRUE, NOW())
         ON CONFLICT (user_id, device_identifier)
         DO UPDATE SET device_name = EXCLUDED.device_name, platform = EXCLUDED.platform, push_token = EXCLUDED.push_token, is_active = TRUE, last_seen_at = NOW()
         RETURNING id, device_identifier, device_name, platform;`,
        [user.id, input.device.identifier, input.device.name, input.device.platform, input.device.pushToken ?? null]
      );
      const device = deviceRes.rows[0];

      // Create session
      const rawRefreshToken = generateRefreshToken();
      const refreshTokenHash = hashRefreshToken(rawRefreshToken);
      const expiresAt = new Date(Date.now() + env.REFRESH_TOKEN_EXPIRY_DAYS * 24 * 60 * 60 * 1000);

      const sessionRes = await client.query<{ id: string }>(
        `INSERT INTO sessions (user_id, device_id, refresh_token_hash, user_agent, ip_address, expires_at)
         VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING id;`,
        [user.id, device.id, refreshTokenHash, userAgent ?? null, ipAddress ?? null, expiresAt]
      );
      const session = sessionRes.rows[0];

      const accessToken = generateAccessToken({
        userId: user.id,
        deviceId: device.id,
        sessionId: session.id,
      });

      return {
        user: {
          id: user.id,
          phoneNumber: decryptedPhone,
          displayName: user.display_name,
        },
        device: {
          id: device.id,
          identifier: device.device_identifier,
          name: device.device_name,
          platform: device.platform,
        },
        tokens: {
          accessToken,
          refreshToken: rawRefreshToken,
          expiresIn: env.ACCESS_TOKEN_EXPIRY_SECONDS,
        },
      };
    });
  }

  async refreshToken(rawRefreshToken: string): Promise<{ accessToken: string; refreshToken: string; expiresIn: number }> {
    const tokenHash = hashRefreshToken(rawRefreshToken);

    const sessionRes = await pool.query<{
      id: string;
      user_id: string;
      device_id: string;
      is_revoked: boolean;
      expires_at: Date;
    }>(
      `SELECT id, user_id, device_id, is_revoked, expires_at
       FROM sessions
       WHERE refresh_token_hash = $1;`,
      [tokenHash]
    );

    if (sessionRes.rows.length === 0) {
      throw new UnauthorizedError('Invalid refresh token');
    }

    const session = sessionRes.rows[0];

    if (session.is_revoked) {
      throw new UnauthorizedError('Session has been revoked');
    }

    if (new Date(session.expires_at) < new Date()) {
      throw new UnauthorizedError('Refresh token has expired');
    }

    // Refresh token rotation: Issue brand new refresh token and update hash in DB
    const newRawRefreshToken = generateRefreshToken();
    const newRefreshTokenHash = hashRefreshToken(newRawRefreshToken);

    await pool.query(
      `UPDATE sessions
       SET refresh_token_hash = $1, updated_at = NOW()
       WHERE id = $2;`,
      [newRefreshTokenHash, session.id]
    );

    const accessToken = generateAccessToken({
      userId: session.user_id,
      deviceId: session.device_id,
      sessionId: session.id,
    });

    return {
      accessToken,
      refreshToken: newRawRefreshToken,
      expiresIn: env.ACCESS_TOKEN_EXPIRY_SECONDS,
    };
  }

  async logout(sessionId: string): Promise<void> {
    await pool.query(
      `UPDATE sessions SET is_revoked = TRUE, updated_at = NOW() WHERE id = $1;`,
      [sessionId]
    );
  }

  async revokeAllUserSessions(userId: string): Promise<void> {
    await pool.query(
      `UPDATE sessions SET is_revoked = TRUE, updated_at = NOW() WHERE user_id = $1;`,
      [userId]
    );
  }
}

export const authService = new AuthService();
