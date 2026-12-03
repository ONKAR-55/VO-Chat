import { Request, Response, NextFunction } from 'express';
import { pool } from '../../database/index.js';
import {
  UnauthorizedError,
  NotFoundError,
  BadRequestError,
  ConflictError,
} from '../../common/errors/index.js';
import {
  decryptPhoneNumber,
  encryptPhoneNumber,
  hashPhoneNumber,
  normalizePhoneNumber,
  hashPassword,
  verifyPassword,
  verifySupabasePhoneToken,
} from '../../common/auth/crypto.js';

export async function getProfile(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();

    const userRes = await pool.query<{
      id: string;
      phone_number_encrypted: string | null;
      phone_number: string | null;
      username: string | null;
      display_name: string | null;
      status: string;
      created_at: Date;
    }>(
      `SELECT id, phone_number_encrypted, phone_number, username, display_name, status, created_at
       FROM users
       WHERE id = $1;`,
      [req.user.userId]
    );

    if (userRes.rows.length === 0) {
      throw new NotFoundError('User not found');
    }

    const u = userRes.rows[0];
    const decryptedPhone = u.phone_number_encrypted
      ? decryptPhoneNumber(u.phone_number_encrypted)
      : (u.phone_number || '');

    res.json({
      success: true,
      data: {
        id: u.id,
        phoneNumber: decryptedPhone,
        username: u.username,
        displayName: u.display_name,
        status: u.status,
        createdAt: u.created_at,
      },
    });
  } catch (err) {
    next(err);
  }
}

export async function updateProfile(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { displayName, username } = req.body as { displayName?: string; username?: string };

    const updateRes = await pool.query<{
      id: string;
      phone_number_encrypted: string | null;
      phone_number: string | null;
      username: string | null;
      display_name: string | null;
    }>(
      `UPDATE users
       SET display_name = COALESCE($1, display_name),
           username = COALESCE($2, username),
           updated_at = NOW()
       WHERE id = $3
       RETURNING id, phone_number_encrypted, phone_number, username, display_name;`,
      [displayName ?? null, username ?? null, req.user.userId]
    );

    const u = updateRes.rows[0];
    const decryptedPhone = u.phone_number_encrypted
      ? decryptPhoneNumber(u.phone_number_encrypted)
      : (u.phone_number || '');

    res.json({
      success: true,
      data: {
        id: u.id,
        phoneNumber: decryptedPhone,
        username: u.username,
        displayName: u.display_name,
      },
    });
  } catch (err) {
    next(err);
  }
}

/**
 * CR-004: Phone-Number-Only Contact Search (WhatsApp-Style Privacy Model)
 * Only exact normalized E.164 phone numbers resolve a user. Partial, name, or wildcard queries return 0 results.
 */
export async function searchUsers(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();

    const rawQuery = (req.query.phone as string)?.trim() || (req.query.query as string)?.trim();
    if (!rawQuery) {
      throw new BadRequestError('Phone number query is required');
    }

    // Require phone format (+ and at least 7 digits). If not a valid phone number, return empty list (no username searches)
    const normalized = normalizePhoneNumber(rawQuery);
    const isPhonePattern = /^\+[0-9]{7,16}$/.test(normalized);

    if (!isPhonePattern) {
      // Per acceptance criteria: Searching by display name or partial digits returns zero results
      res.json({
        success: true,
        data: [],
      });
      return;
    }

    const phoneHash = hashPhoneNumber(normalized);

    // Exact O(1) indexed lookup on phone_number_hash
    const usersRes = await pool.query<{
      id: string;
      phone_number_encrypted: string | null;
      phone_number: string | null;
      display_name: string | null;
    }>(
      `SELECT id, phone_number_encrypted, phone_number, display_name
       FROM users
       WHERE id != $1 AND status = 'active'
         AND (phone_number_hash = $2 OR phone_number = $3)
       LIMIT 1;`,
      [req.user.userId, phoneHash, normalized]
    );

    if (usersRes.rows.length === 0) {
      res.json({
        success: true,
        data: [],
      });
      return;
    }

    const matched = usersRes.rows[0];
    const decryptedPhone = matched.phone_number_encrypted
      ? decryptPhoneNumber(matched.phone_number_encrypted)
      : (matched.phone_number || normalized);

    res.json({
      success: true,
      data: [
        {
          id: matched.id,
          phoneNumber: decryptedPhone,
          displayName: matched.display_name,
        },
      ],
    });
  } catch (err) {
    next(err);
  }
}

/**
 * CR-006: Block user
 */
export async function blockUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { blockedId } = req.body as { blockedId?: string };

    if (!blockedId) {
      throw new BadRequestError('blockedId is required');
    }

    if (blockedId === req.user.userId) {
      throw new BadRequestError('Cannot block yourself');
    }

    await pool.query(
      `INSERT INTO blocked_users (blocker_id, blocked_id)
       VALUES ($1, $2)
       ON CONFLICT (blocker_id, blocked_id) DO NOTHING;`,
      [req.user.userId, blockedId]
    );

    res.json({
      success: true,
      message: 'User blocked successfully',
    });
  } catch (err) {
    next(err);
  }
}

/**
 * CR-006: Unblock user
 */
export async function unblockUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { blockedId } = req.body as { blockedId?: string };

    if (!blockedId) {
      throw new BadRequestError('blockedId is required');
    }

    await pool.query(
      `DELETE FROM blocked_users
       WHERE blocker_id = $1 AND blocked_id = $2;`,
      [req.user.userId, blockedId]
    );

    res.json({
      success: true,
      message: 'User unblocked successfully',
    });
  } catch (err) {
    next(err);
  }
}

/**
 * CR-006 / CR-007: List blocked users
 */
export async function getBlockedUsers(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();

    const blockedRes = await pool.query<{
      id: string;
      phone_number_encrypted: string | null;
      phone_number: string | null;
      display_name: string | null;
      created_at: Date;
    }>(
      `SELECT u.id, u.phone_number_encrypted, u.phone_number, u.display_name, b.created_at
       FROM blocked_users b
       JOIN users u ON u.id = b.blocked_id
       WHERE b.blocker_id = $1
       ORDER BY b.created_at DESC;`,
      [req.user.userId]
    );

    const blockedList = blockedRes.rows.map((row) => ({
      id: row.id,
      displayName: row.display_name,
      phoneNumber: row.phone_number_encrypted
        ? decryptPhoneNumber(row.phone_number_encrypted)
        : (row.phone_number || ''),
      blockedAt: row.created_at,
    }));

    res.json({
      success: true,
      data: blockedList,
    });
  } catch (err) {
    next(err);
  }
}

/**
 * CR-007: Change Password (requires current password verification)
 */
export async function changePassword(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { currentPassword, newPassword } = req.body as {
      currentPassword?: string;
      newPassword?: string;
    };

    if (!currentPassword || !newPassword) {
      throw new BadRequestError('currentPassword and newPassword are required');
    }

    if (newPassword.length < 8) {
      throw new BadRequestError('New password must be at least 8 characters');
    }

    const userRes = await pool.query<{
      password_hash: string;
      password_salt: string;
    }>(
      `SELECT password_hash, password_salt
       FROM users
       WHERE id = $1;`,
      [req.user.userId]
    );

    if (userRes.rows.length === 0) {
      throw new NotFoundError('User not found');
    }

    const { password_hash, password_salt } = userRes.rows[0];
    const isCurrentValid = await verifyPassword(currentPassword, password_hash, password_salt);
    if (!isCurrentValid) {
      throw new UnauthorizedError('Current password is incorrect');
    }

    const { hash: newHash, salt: newSalt } = await hashPassword(newPassword);

    await pool.query(
      `UPDATE users
       SET password_hash = $1, password_salt = $2, updated_at = NOW()
       WHERE id = $3;`,
      [newHash, newSalt, req.user.userId]
    );

    res.json({
      success: true,
      message: 'Password updated successfully',
    });
  } catch (err) {
    next(err);
  }
}

/**
 * CR-007: Change Phone Number (requires Supabase OTP token verification)
 */
export async function changePhone(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { newPhoneNumber, supabaseToken } = req.body as {
      newPhoneNumber?: string;
      supabaseToken?: string;
    };

    if (!newPhoneNumber || !supabaseToken) {
      throw new BadRequestError('newPhoneNumber and supabaseToken are required');
    }

    await verifySupabasePhoneToken(supabaseToken, newPhoneNumber);

    const normalizedNew = normalizePhoneNumber(newPhoneNumber);
    const newHash = hashPhoneNumber(normalizedNew);
    const newEncrypted = encryptPhoneNumber(normalizedNew);

    const conflictRes = await pool.query(
      `SELECT id FROM users WHERE (phone_number_hash = $1 OR phone_number = $2) AND id != $3;`,
      [newHash, normalizedNew, req.user.userId]
    );

    if (conflictRes.rows.length > 0) {
      throw new ConflictError('An account with this new phone number already exists');
    }

    await pool.query(
      `UPDATE users
       SET phone_number_encrypted = $1,
           phone_number_hash = $2,
           phone_number = NULL,
           updated_at = NOW()
       WHERE id = $3;`,
      [newEncrypted, newHash, req.user.userId]
    );

    res.json({
      success: true,
      data: {
        phoneNumber: normalizedNew,
      },
      message: 'Phone number updated successfully',
    });
  } catch (err) {
    if ((err as { code?: string })?.code === '23505') {
      next(new ConflictError('An account with this new phone number already exists'));
      return;
    }
    next(err);
  }
}
