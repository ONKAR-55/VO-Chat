import { Request, Response, NextFunction } from 'express';
import { pool, withTransaction } from '../../database/index.js';
import { UnauthorizedError, NotFoundError } from '../../common/errors/index.js';
import { PublishKeyBundleInput, ReplenishPrekeysInput } from './key-bundles.schemas.js';

export async function publishKeyBundle(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const userId = req.user.userId;
    const deviceId = req.user.deviceId;
    const input = req.body as PublishKeyBundleInput;

    await withTransaction(async (client) => {
      // Upsert identity & signed prekey bundle
      await client.query(
        `INSERT INTO device_key_bundles (
           device_id, user_id, identity_key, signed_prekey_id, signed_prekey, signed_prekey_signature, updated_at
         )
         VALUES ($1, $2, $3, $4, $5, $6, NOW())
         ON CONFLICT (device_id)
         DO UPDATE SET
           identity_key = EXCLUDED.identity_key,
           signed_prekey_id = EXCLUDED.signed_prekey_id,
           signed_prekey = EXCLUDED.signed_prekey,
           signed_prekey_signature = EXCLUDED.signed_prekey_signature,
           updated_at = NOW();`,
        [
          deviceId,
          userId,
          input.identityKey,
          input.signedPrekeyId,
          input.signedPrekey,
          input.signedPrekeySignature,
        ]
      );

      // Insert one-time prekeys
      if (input.oneTimePrekeys.length > 0) {
        for (const otpk of input.oneTimePrekeys) {
          await client.query(
            `INSERT INTO one_time_prekeys (device_id, user_id, key_id, public_key, is_consumed)
             VALUES ($1, $2, $3, $4, FALSE)
             ON CONFLICT (device_id, key_id) DO NOTHING;`,
            [deviceId, userId, otpk.keyId, otpk.publicKey]
          );
        }
      }
    });

    res.status(200).json({
      success: true,
      message: 'Key bundle published successfully',
      oneTimeKeysCount: input.oneTimePrekeys.length,
    });
  } catch (err) {
    next(err);
  }
}

export async function getUserPrekeyBundles(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const targetUserId = req.params.userId;

    // Get all active devices with key bundles for this user
    const bundlesRes = await pool.query<{
      device_id: string;
      identity_key: string;
      signed_prekey_id: number;
      signed_prekey: string;
      signed_prekey_signature: string;
    }>(
      `SELECT dkb.device_id, dkb.identity_key, dkb.signed_prekey_id, dkb.signed_prekey, dkb.signed_prekey_signature
       FROM device_key_bundles dkb
       JOIN devices d ON d.id = dkb.device_id
       WHERE dkb.user_id = $1 AND d.is_active = TRUE;`,
      [targetUserId]
    );

    if (bundlesRes.rows.length === 0) {
      throw new NotFoundError('No published key bundles found for user');
    }

    const deviceBundles = [];

    for (const b of bundlesRes.rows) {
      // Atomically claim one unconsumed one-time prekey
      const otpkRes = await pool.query<{ key_id: number; public_key: string }>(
        `UPDATE one_time_prekeys
         SET is_consumed = TRUE, consumed_at = NOW()
         WHERE id = (
           SELECT id FROM one_time_prekeys
           WHERE device_id = $1 AND is_consumed = FALSE
           ORDER BY key_id ASC
           LIMIT 1
           FOR UPDATE SKIP LOCKED
         )
         RETURNING key_id, public_key;`,
        [b.device_id]
      );

      const otpk = otpkRes.rows.length > 0 ? {
        keyId: otpkRes.rows[0].key_id,
        publicKey: otpkRes.rows[0].public_key,
      } : undefined;

      deviceBundles.push({
        deviceId: b.device_id,
        identityKey: b.identity_key,
        signedPrekeyId: b.signed_prekey_id,
        signedPrekey: b.signed_prekey,
        signedPrekeySignature: b.signed_prekey_signature,
        oneTimePrekey: otpk,
      });
    }

    res.status(200).json({
      success: true,
      data: deviceBundles,
    });
  } catch (err) {
    next(err);
  }
}

export async function replenishOneTimePrekeys(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const userId = req.user.userId;
    const deviceId = req.user.deviceId;
    const input = req.body as ReplenishPrekeysInput;

    await withTransaction(async (client) => {
      for (const otpk of input.oneTimePrekeys) {
        await client.query(
          `INSERT INTO one_time_prekeys (device_id, user_id, key_id, public_key, is_consumed)
           VALUES ($1, $2, $3, $4, FALSE)
           ON CONFLICT (device_id, key_id) DO NOTHING;`,
          [deviceId, userId, otpk.keyId, otpk.publicKey]
        );
      }
    });

    const countRes = await pool.query<{ count: string }>(
      'SELECT COUNT(*)::text AS count FROM one_time_prekeys WHERE device_id = $1 AND is_consumed = FALSE;',
      [deviceId]
    );

    res.status(200).json({
      success: true,
      message: 'One-time prekeys replenished successfully',
      remainingUnconsumedCount: parseInt(countRes.rows[0].count, 10),
    });
  } catch (err) {
    next(err);
  }
}

export async function getPrekeyCount(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const deviceId = req.user.deviceId;

    const countRes = await pool.query<{ count: string }>(
      'SELECT COUNT(*)::text AS count FROM one_time_prekeys WHERE device_id = $1 AND is_consumed = FALSE;',
      [deviceId]
    );

    res.status(200).json({
      success: true,
      data: {
        unconsumedCount: parseInt(countRes.rows[0].count, 10),
      },
    });
  } catch (err) {
    next(err);
  }
}
