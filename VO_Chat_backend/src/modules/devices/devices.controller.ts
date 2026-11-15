import { Request, Response, NextFunction } from 'express';
import { pool } from '../../database/index.js';
import { UnauthorizedError, NotFoundError } from '../../common/errors/index.js';

export async function listUserDevices(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();

    const devicesRes = await pool.query<{
      id: string;
      device_identifier: string;
      device_name: string;
      platform: string;
      is_active: boolean;
      last_seen_at: Date;
      created_at: Date;
    }>(
      `SELECT id, device_identifier, device_name, platform, is_active, last_seen_at, created_at
       FROM devices
       WHERE user_id = $1
       ORDER BY last_seen_at DESC;`,
      [req.user.userId]
    );

    res.json({
      success: true,
      data: devicesRes.rows.map((d) => ({
        id: d.id,
        identifier: d.device_identifier,
        name: d.device_name,
        platform: d.platform,
        isActive: d.is_active,
        isCurrentDevice: d.id === req.user?.deviceId,
        lastSeenAt: d.last_seen_at,
        createdAt: d.created_at,
      })),
    });
  } catch (err) {
    next(err);
  }
}

export async function revokeDevice(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { deviceId } = req.params;

    // Verify device belongs to user
    const checkRes = await pool.query('SELECT id FROM devices WHERE id = $1 AND user_id = $2;', [
      deviceId,
      req.user.userId,
    ]);

    if (checkRes.rows.length === 0) {
      throw new NotFoundError('Device not found or not owned by user');
    }

    // Mark device inactive and revoke all sessions for this device
    await pool.query('UPDATE devices SET is_active = FALSE, updated_at = NOW() WHERE id = $1;', [
      deviceId,
    ]);
    await pool.query('UPDATE sessions SET is_revoked = TRUE, updated_at = NOW() WHERE device_id = $1;', [
      deviceId,
    ]);

    res.json({
      success: true,
      message: 'Device revoked successfully',
      deviceId,
    });
  } catch (err) {
    next(err);
  }
}
