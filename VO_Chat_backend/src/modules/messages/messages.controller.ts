import { Request, Response, NextFunction } from 'express';
import { pool, withTransaction } from '../../database/index.js';
import { UnauthorizedError, NotFoundError, BadRequestError } from '../../common/errors/index.js';
import { socketGateway } from '../../realtime/index.js';
import { notificationService } from '../notifications/index.js';

export async function getConversationMessages(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { conversationId } = req.params;
    const limit = Math.min(Number(req.query.limit) || 50, 100);
    const beforeSequence = req.query.beforeSequence ? Number(req.query.beforeSequence) : null;

    // Verify membership
    const memberCheck = await pool.query(
      'SELECT id, last_read_sequence_number FROM conversation_members WHERE conversation_id = $1 AND user_id = $2;',
      [conversationId, req.user.userId]
    );

    if (memberCheck.rows.length === 0) {
      throw new NotFoundError('Conversation not found or access denied');
    }

    let queryText: string;
    let params: unknown[];

    if (beforeSequence) {
      queryText = `
        SELECT id, conversation_id, sender_id, sender_device_id, sequence_number,
               envelope_type, payload, client_timestamp, server_timestamp, delivery_status
        FROM messages
        WHERE conversation_id = $1 AND sequence_number < $2
        ORDER BY sequence_number DESC
        LIMIT $3;
      `;
      params = [conversationId, beforeSequence, limit];
    } else {
      queryText = `
        SELECT id, conversation_id, sender_id, sender_device_id, sequence_number,
               envelope_type, payload, client_timestamp, server_timestamp, delivery_status
        FROM messages
        WHERE conversation_id = $1
        ORDER BY sequence_number DESC
        LIMIT $2;
      `;
      params = [conversationId, limit];
    }

    const messagesRes = await pool.query(queryText, params);
    const messages = messagesRes.rows.reverse(); // Chronological order for client

    // Update last_read_sequence_number for current user if new messages exist
    if (messages.length > 0) {
      const maxSeq = messages[messages.length - 1].sequence_number;
      await pool.query(
        `UPDATE conversation_members
         SET last_read_sequence_number = GREATEST(last_read_sequence_number, $1)
         WHERE conversation_id = $2 AND user_id = $3;`,
        [maxSeq, conversationId, req.user.userId]
      );
    }

    res.json({
      success: true,
      data: messages,
    });
  } catch (err) {
    next(err);
  }
}

export async function sendMessageRest(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { id, conversationId, payload, envelopeType, clientTimestamp } = req.body as {
      id?: string;
      conversationId?: string;
      payload?: string;
      envelopeType?: string;
      clientTimestamp?: string;
    };

    if (!id || !conversationId || !payload) {
      throw new BadRequestError('id, conversationId, and payload are required');
    }

    // Verify membership
    const memberCheck = await pool.query(
      'SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2;',
      [conversationId, req.user.userId]
    );
    if (memberCheck.rows.length === 0) {
      throw new NotFoundError('Conversation not found or access denied');
    }

    const savedMessage = await withTransaction(async (client) => {
      // Idempotency check
      const existing = await client.query('SELECT * FROM messages WHERE id = $1;', [id]);
      if (existing.rows.length > 0) return existing.rows[0];

      // Next sequence
      const seqRes = await client.query<{ current_sequence: string }>(
        `INSERT INTO conversation_sequences (conversation_id, current_sequence)
         VALUES ($1, 1)
         ON CONFLICT (conversation_id)
         DO UPDATE SET current_sequence = conversation_sequences.current_sequence + 1
         RETURNING current_sequence;`,
        [conversationId]
      );
      const sequenceNumber = Number(seqRes.rows[0].current_sequence);

      const msgRes = await client.query(
        `INSERT INTO messages (
           id, conversation_id, sender_id, sender_device_id, sequence_number,
           envelope_type, payload, client_timestamp, delivery_status
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, 'sent')
         RETURNING *;`,
        [
          id,
          conversationId,
          req.user!.userId,
          req.user!.deviceId,
          sequenceNumber,
          envelopeType ?? 'text',
          payload,
          clientTimestamp || new Date().toISOString(),
        ]
      );

      await client.query('UPDATE conversations SET updated_at = NOW() WHERE id = $1;', [
        conversationId,
      ]);

      return msgRes.rows[0];
    });

    // CR-006: Check if recipient has blocked sender
    const partnerRes = await pool.query<{ user_id: string }>(
      'SELECT user_id FROM conversation_members WHERE conversation_id = $1 AND user_id != $2;',
      [conversationId, req.user!.userId]
    );

    let isBlockedByRecipient = false;
    if (partnerRes.rows.length > 0) {
      const recipientId = partnerRes.rows[0].user_id;
      const blockCheck = await pool.query(
        'SELECT 1 FROM blocked_users WHERE blocker_id = $1 AND blocked_id = $2;',
        [recipientId, req.user!.userId]
      );
      isBlockedByRecipient = blockCheck.rows.length > 0;
    }

    // Only notify recipient and dispatch push notifications if sender is NOT blocked
    if (!isBlockedByRecipient) {
      const io = socketGateway.getIo();
      if (io) {
        io.to(`conv:${conversationId}`).emit('message:new', savedMessage);
      }

      notificationService
        .notifyNewMessage(
          conversationId,
          req.user!.userId,
          savedMessage.id,
          savedMessage.sequence_number
        )
        .catch(() => {});
    }

    res.status(201).json({
      success: true,
      data: savedMessage,
    });
  } catch (err) {
    next(err);
  }
}

export async function syncMessages(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    if (!req.user) throw new UnauthorizedError();
    const { conversationId } = req.params;
    const sinceSequence = Number(req.query.sinceSequence || 0);
    const limit = Math.min(Number(req.query.limit) || 100, 200);

    // Verify membership
    const memberCheck = await pool.query(
      'SELECT id, last_read_sequence_number FROM conversation_members WHERE conversation_id = $1 AND user_id = $2;',
      [conversationId, req.user.userId]
    );

    if (memberCheck.rows.length === 0) {
      throw new NotFoundError('Conversation not found or access denied');
    }

    const messagesRes = await pool.query(
      `SELECT id, conversation_id, sender_id, sender_device_id, sequence_number,
              envelope_type, payload, client_timestamp, server_timestamp, delivery_status
       FROM messages
       WHERE conversation_id = $1 AND sequence_number > $2
       ORDER BY sequence_number ASC
       LIMIT $3;`,
      [conversationId, sinceSequence, limit]
    );

    res.json({
      success: true,
      data: messagesRes.rows,
    });
  } catch (err) {
    next(err);
  }
}
