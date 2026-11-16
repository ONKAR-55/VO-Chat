import { Request, Response, NextFunction } from 'express';
import { pool } from '../../database/index.js';
import { UnauthorizedError, NotFoundError, BadRequestError } from '../../common/errors/index.js';

export async function getProfile(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();

    const userRes = await pool.query<{
      id: string;
      phone_number: string;
      username: string | null;
      display_name: string | null;
      status: string;
      created_at: Date;
    }>(
      `SELECT id, phone_number, username, display_name, status, created_at
       FROM users
       WHERE id = $1;`,
      [req.user.userId]
    );

    if (userRes.rows.length === 0) {
      throw new NotFoundError('User not found');
    }

    const u = userRes.rows[0];
    res.json({
      success: true,
      data: {
        id: u.id,
        phoneNumber: u.phone_number,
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
      phone_number: string;
      username: string | null;
      display_name: string | null;
    }>(
      `UPDATE users
       SET display_name = COALESCE($1, display_name),
           username = COALESCE($2, username),
           updated_at = NOW()
       WHERE id = $3
       RETURNING id, phone_number, username, display_name;`,
      [displayName ?? null, username ?? null, req.user.userId]
    );

    res.json({
      success: true,
      data: updateRes.rows[0],
    });
  } catch (err) {
    next(err);
  }
}

export async function searchUsers(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();

    const query = (req.query.query as string)?.trim() || (req.query.phone as string)?.trim();
    if (!query) {
      throw new BadRequestError('Search query is required (query or phone)');
    }

    // Search by exact phone number or username prefix (excluding the searching user)
    const usersRes = await pool.query<{
      id: string;
      phone_number: string;
      username: string | null;
      display_name: string | null;
    }>(
      `SELECT id, phone_number, username, display_name
       FROM users
       WHERE id != $1 AND status = 'active'
         AND (phone_number = $2 OR username ILIKE $3)
       LIMIT 20;`,
      [req.user.userId, query, `${query}%`]
    );

    res.json({
      success: true,
      data: usersRes.rows.map((u) => ({
        id: u.id,
        phoneNumber: u.phone_number,
        username: u.username,
        displayName: u.display_name,
      })),
    });
  } catch (err) {
    next(err);
  }
}
