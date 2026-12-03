import { Request, Response, NextFunction } from 'express';
import { pool } from '../../database/index.js';
import { UnauthorizedError, NotFoundError, BadRequestError } from '../../common/errors/index.js';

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
       WHERE user_id = $1 AND is_active = TRUE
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
    await pool.query('UPDATE devices SET is_active = FALSE, push_token = NULL, updated_at = NOW() WHERE id = $1;', [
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

export async function updatePushToken(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { deviceId } = req.params;
    const { pushToken } = req.body as { pushToken?: string };

    if (!pushToken || typeof pushToken !== 'string' || pushToken.trim().length === 0) {
      throw new BadRequestError('pushToken is required and must be non-empty');
    }

    // Verify device belongs to user
    const checkRes = await pool.query('SELECT id FROM devices WHERE id = $1 AND user_id = $2;', [
      deviceId,
      req.user.userId,
    ]);

    if (checkRes.rows.length === 0) {
      throw new NotFoundError('Device not found or not owned by user');
    }

    // Deduplicate: If another device record held this token, clear it from that device
    await pool.query(
      'UPDATE devices SET push_token = NULL, updated_at = NOW() WHERE push_token = $1 AND id != $2;',
      [pushToken.trim(), deviceId]
    );

    // Update token on current device
    await pool.query(
      `UPDATE devices 
       SET push_token = $1, push_token_updated_at = NOW(), updated_at = NOW() 
       WHERE id = $2;`,
      [pushToken.trim(), deviceId]
    );

    res.json({
      success: true,
      message: 'Push token registered successfully',
      deviceId,
    });
  } catch (err) {
    next(err);
  }
}

export async function removePushToken(req: Request, res: Response, next: NextFunction): Promise<void> {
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

    await pool.query(
      `UPDATE devices 
       SET push_token = NULL, push_token_updated_at = NOW(), updated_at = NOW() 
       WHERE id = $1;`,
      [deviceId]
    );

    res.json({
      success: true,
      message: 'Push token removed successfully',
      deviceId,
    });
  } catch (err) {
    next(err);
  }
}
