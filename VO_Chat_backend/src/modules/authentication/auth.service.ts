import { pool, withTransaction } from '../../database/index.js';
import {
  hashPassword,
  verifyPassword,
  generateRefreshToken,
  hashRefreshToken,
  generateAccessToken,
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
    const existing = await pool.query('SELECT id FROM users WHERE phone_number = $1;', [
      input.phoneNumber,
    ]);

    if (existing.rows.length > 0) {
      throw new ConflictError('An account with this phone number already exists');
    }

    const { hash, salt } = await hashPassword(input.password);

    return withTransaction(async (client) => {
      // Create user
      const userRes = await client.query<{ id: string; phone_number: string; display_name: string | null }>(
        `INSERT INTO users (phone_number, password_hash, password_salt, display_name)
         VALUES ($1, $2, $3, $4)
         RETURNING id, phone_number, display_name;`,
        [input.phoneNumber, hash, salt, input.displayName ?? null]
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
          phoneNumber: user.phone_number,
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
    const userRes = await pool.query<{
      id: string;
      phone_number: string;
      password_hash: string;
      password_salt: string;
      display_name: string | null;
      status: string;
    }>(
      `SELECT id, phone_number, password_hash, password_salt, display_name, status
       FROM users
       WHERE phone_number = $1;`,
      [input.phoneNumber]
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
          phoneNumber: user.phone_number,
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
