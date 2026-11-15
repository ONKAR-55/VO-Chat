import { Request, Response, NextFunction } from 'express';
import { UnauthorizedError } from '../errors/index.js';
import { verifyAccessToken, TokenPayload } from '../auth/crypto.js';
import { pool } from '../../database/index.js';

// Extend Express Request type
declare global {
  namespace Express {
    interface Request {
      user?: TokenPayload;
    }
  }
}

export async function authenticate(
  req: Request,
  _res: Response,
  next: NextFunction
): Promise<void> {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return next(new UnauthorizedError('Missing or malformed Authorization header'));
  }

  const token = authHeader.substring(7).trim();

  try {
    const payload = verifyAccessToken(token);

    // Verify session has not been revoked in the database
    const sessionRes = await pool.query<{ is_revoked: boolean; expires_at: Date }>(
      'SELECT is_revoked, expires_at FROM sessions WHERE id = $1;',
      [payload.sessionId]
    );

    if (sessionRes.rows.length === 0) {
      return next(new UnauthorizedError('Session does not exist'));
    }

    const session = sessionRes.rows[0];
    if (session.is_revoked) {
      return next(new UnauthorizedError('Session has been revoked'));
    }

    if (new Date(session.expires_at) < new Date()) {
      return next(new UnauthorizedError('Session has expired'));
    }

    req.user = payload;
    next();
  } catch (err) {
    next(err);
  }
}
