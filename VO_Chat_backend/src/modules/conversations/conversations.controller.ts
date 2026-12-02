import { Request, Response, NextFunction } from 'express';
import { pool, withTransaction } from '../../database/index.js';
import { UnauthorizedError, NotFoundError, BadRequestError } from '../../common/errors/index.js';
import { decryptPhoneNumber } from '../../common/auth/crypto.js';

function resolveDecryptedPhone(encrypted: string | null | undefined, legacy: string | null | undefined): string {
  if (encrypted) {
    const decrypted = decryptPhoneNumber(encrypted);
    if (decrypted) return decrypted;
  }
  return legacy ?? '';
}

export async function createOrGetConversation(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { partnerUserId } = req.body as { partnerUserId?: string };

    if (!partnerUserId) {
      throw new BadRequestError('partnerUserId is required');
    }

    if (partnerUserId === req.user.userId) {
      throw new BadRequestError('Cannot start a conversation with yourself');
    }

    // Check if partner exists
    const partnerCheck = await pool.query<{
      id: string;
      phone_number_encrypted: string | null;
      phone_number: string | null;
      display_name: string | null;
    }>(
      'SELECT id, phone_number_encrypted, phone_number, display_name FROM users WHERE id = $1;',
      [partnerUserId]
    );
    if (partnerCheck.rows.length === 0) {
      throw new NotFoundError('Partner user not found');
    }
    const partner = partnerCheck.rows[0];
    const partnerPhone = resolveDecryptedPhone(partner.phone_number_encrypted, partner.phone_number);

    // Check if direct conversation already exists between both users
    const existingRes = await pool.query<{ conversation_id: string }>(
      `SELECT m1.conversation_id
       FROM conversation_members m1
       JOIN conversation_members m2 ON m1.conversation_id = m2.conversation_id
       JOIN conversations c ON c.id = m1.conversation_id
       WHERE c.type = 'direct'
         AND m1.user_id = $1
         AND m2.user_id = $2
       LIMIT 1;`,
      [req.user.userId, partnerUserId]
    );

    if (existingRes.rows.length > 0) {
      const convId = existingRes.rows[0].conversation_id;
      res.status(200).json({
        success: true,
        data: {
          id: convId,
          type: 'direct',
          partner: {
            id: partner.id,
            phoneNumber: partnerPhone,
            displayName: partner.display_name,
          },
          isNew: false,
        },
      });
      return;
    }

    // Create new conversation
    const result = await withTransaction(async (client) => {
      const convRes = await client.query<{ id: string }>(
        "INSERT INTO conversations (type) VALUES ('direct') RETURNING id;"
      );
      const conversationId = convRes.rows[0].id;

      // Add members
      await client.query(
        `INSERT INTO conversation_members (conversation_id, user_id, role)
         VALUES ($1, $2, 'member'), ($1, $3, 'member');`,
        [conversationId, req.user!.userId, partnerUserId]
      );

      // Initialize sequence
      await client.query(
        'INSERT INTO conversation_sequences (conversation_id, current_sequence) VALUES ($1, 0);',
        [conversationId]
      );

      return {
        id: conversationId,
        type: 'direct',
        partner: {
          id: partner.id,
          phoneNumber: partnerPhone,
          displayName: partner.display_name,
        },
        isNew: true,
      };
    });

    res.status(201).json({
      success: true,
      data: result,
    });
  } catch (err) {
    next(err);
  }
}

export async function listConversations(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();

    const query = `
      SELECT
        c.id,
        c.type,
        c.updated_at,
        cm.scv_enabled,
        cm.last_read_sequence_number,
        u.id AS partner_id,
        u.phone_number_encrypted AS partner_phone_encrypted,
        u.phone_number AS partner_phone,
        u.display_name AS partner_name,
        (
          SELECT json_build_object(
            'id', m.id,
            'sequenceNumber', m.sequence_number,
            'payload', m.payload,
            'serverTimestamp', m.server_timestamp,
            'senderId', m.sender_id,
            'deliveryStatus', m.delivery_status
          )
          FROM messages m
          WHERE m.conversation_id = c.id
          ORDER BY m.sequence_number DESC
          LIMIT 1
        ) AS last_message,
        (
          SELECT COUNT(*)::int
          FROM messages m
          WHERE m.conversation_id = c.id
            AND m.sequence_number > cm.last_read_sequence_number
            AND m.sender_id != $1
        ) AS unread_count
      FROM conversations c
      JOIN conversation_members cm ON cm.conversation_id = c.id AND cm.user_id = $1
      JOIN conversation_members partner_m ON partner_m.conversation_id = c.id AND partner_m.user_id != $1
      JOIN users u ON u.id = partner_m.user_id
      ORDER BY c.updated_at DESC;
    `;

    const resDb = await pool.query(query, [req.user.userId]);

    const conversations = resDb.rows.map((row) => ({
      id: row.id,
      type: row.type,
      updatedAt: row.updated_at,
      scvEnabled: row.scv_enabled,
      unreadCount: row.unread_count,
      partner: {
        id: row.partner_id,
        phoneNumber: resolveDecryptedPhone(row.partner_phone_encrypted, row.partner_phone),
        displayName: row.partner_name,
      },
      lastMessage: row.last_message,
    }));

    res.json({
      success: true,
      data: conversations,
    });
  } catch (err) {
    next(err);
  }
}

export async function getConversation(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { id } = req.params;

    // Verify membership
    const memberCheck = await pool.query(
      'SELECT scv_enabled FROM conversation_members WHERE conversation_id = $1 AND user_id = $2;',
      [id, req.user.userId]
    );

    if (memberCheck.rows.length === 0) {
      throw new NotFoundError('Conversation not found or access denied');
    }

    const partnerRes = await pool.query<{
      id: string;
      phone_number_encrypted: string | null;
      phone_number: string | null;
      display_name: string | null;
    }>(
      `SELECT u.id, u.phone_number_encrypted, u.phone_number, u.display_name
       FROM conversation_members cm
       JOIN users u ON u.id = cm.user_id
       WHERE cm.conversation_id = $1 AND cm.user_id != $2;`,
      [id, req.user.userId]
    );

    const partner = partnerRes.rows[0];

    res.json({
      success: true,
      data: {
        id,
        scvEnabled: memberCheck.rows[0].scv_enabled,
        partner: partner
          ? {
              id: partner.id,
              phoneNumber: resolveDecryptedPhone(partner.phone_number_encrypted, partner.phone_number),
              displayName: partner.display_name,
            }
          : null,
      },
    });
  } catch (err) {
    next(err);
  }
}

export async function toggleScvPreference(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { id } = req.params;
    const { enabled } = req.body as { enabled?: boolean };

    const updateRes = await pool.query(
      `UPDATE conversation_members
       SET scv_enabled = $1
       WHERE conversation_id = $2 AND user_id = $3
       RETURNING scv_enabled;`,
      [Boolean(enabled), id, req.user.userId]
    );

    if (updateRes.rows.length === 0) {
      throw new NotFoundError('Conversation not found');
    }

    res.json({
      success: true,
      conversationId: id,
      scvEnabled: updateRes.rows[0].scv_enabled,
    });
  } catch (err) {
    next(err);
  }
}
