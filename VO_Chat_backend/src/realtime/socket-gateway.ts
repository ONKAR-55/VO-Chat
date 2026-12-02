import { Server as HttpServer } from 'node:http';
import { Server, Socket } from 'socket.io';
import { env } from '../config/index.js';
import { logger } from '../common/logging/index.js';
import { verifyAccessToken, TokenPayload } from '../common/auth/crypto.js';
import { pool, withTransaction } from '../database/index.js';
import { notificationService } from '../modules/notifications/index.js';

export interface ClientMessagePayload {
  id: string; // Client UUID for idempotency
  conversationId: string;
  payload: string;
  envelopeType?: string;
  clientTimestamp: string;
}

export class SocketGateway {
  private io: Server | null = null;

  initialize(httpServer: HttpServer): Server {
    this.io = new Server(httpServer, {
      cors: {
        origin: env.CORS_ORIGIN === '*' ? '*' : env.CORS_ORIGIN.split(',').map((o) => o.trim()),
        methods: ['GET', 'POST'],
        credentials: env.CORS_ORIGIN !== '*',
      },
      pingTimeout: 20000,
      pingInterval: 25000,
    });

    // Authentication middleware for socket connections
    this.io.use(async (socket: Socket, next) => {
      try {
        const token =
          socket.handshake.auth?.token ||
          socket.handshake.headers.authorization?.replace(/^Bearer\s+/i, '');

        if (!token) {
          return next(new Error('Authentication required: Missing token'));
        }

        const userPayload = verifyAccessToken(token);

        // Verify session is active, unrevoked, and not expired
        const sessionRes = await pool.query<{ is_revoked: boolean; expires_at?: Date }>(
          'SELECT is_revoked, expires_at FROM sessions WHERE id = $1;',
          [userPayload.sessionId]
        );

        if (sessionRes.rows.length === 0 || sessionRes.rows[0].is_revoked) {
          return next(new Error('Session revoked or invalid'));
        }
        if (sessionRes.rows[0].expires_at && new Date(sessionRes.rows[0].expires_at) < new Date()) {
          return next(new Error('Session has expired'));
        }

        socket.data.user = userPayload;
        next();
      } catch (err) {
        logger.warn({ err }, 'Socket connection authentication failed');
        next(new Error('Authentication failed'));
      }
    });

    this.io.on('connection', (socket: Socket) => {
      const user = socket.data.user as TokenPayload;
      logger.info({ userId: user.userId, socketId: socket.id }, 'User connected to realtime socket');

      // Join user and device rooms
      socket.join(`user:${user.userId}`);
      socket.join(`device:${user.deviceId}`);

      // Handle joining active conversation room
      socket.on('conversation:join', async (conversationId: string, ack?: (res: unknown) => void) => {
        try {
          if (!conversationId || typeof conversationId !== 'string') {
            if (ack) ack({ success: false, error: 'Invalid conversationId' });
            return;
          }
          const isMember = await this.verifyMembership(conversationId, user.userId);
          if (!isMember) {
            if (ack) ack({ success: false, error: 'Unauthorized conversation access' });
            return;
          }
          socket.join(`conv:${conversationId}`);
          if (ack) ack({ success: true, conversationId });
        } catch (err) {
          if (ack) ack({ success: false, error: 'Failed to join conversation' });
        }
      });

      // Handle message submission
      socket.on(
        'message:send',
        async (data: ClientMessagePayload, callback?: (res: unknown) => void) => {
          try {
            if (!data?.id || !data?.conversationId || typeof data?.payload !== 'string' || !data.payload) {
              if (callback) callback({ success: false, error: 'Invalid message payload' });
              return;
            }
            const isMember = await this.verifyMembership(data.conversationId, user.userId);
            if (!isMember) {
              if (callback) callback({ success: false, error: 'Unauthorized: Not a conversation member' });
              return;
            }

            // Save message atomically with monotonic sequence number
            const savedMessage = await this.persistMessage(user.userId, user.deviceId, data);

            // Acknowledge to sender
            if (callback) {
              callback({
                success: true,
                message: savedMessage,
              });
            }

            // CR-006: Check if partner has blocked sender
            const partnerRes = await pool.query<{ user_id: string }>(
              'SELECT user_id FROM conversation_members WHERE conversation_id = $1 AND user_id != $2;',
              [data.conversationId, user.userId]
            );

            let isBlocked = false;
            if (partnerRes.rows.length > 0) {
              const partnerId = partnerRes.rows[0].user_id;
              const blockCheck = await pool.query(
                'SELECT 1 FROM blocked_users WHERE blocker_id = $1 AND blocked_id = $2;',
                [partnerId, user.userId]
              );
              isBlocked = blockCheck.rows.length > 0;
            }

            // Broadcast to conversation room and partner user rooms only if not blocked
            if (!isBlocked) {
              socket.to(`conv:${data.conversationId}`).emit('message:new', savedMessage);
              this.broadcastToConversationPartners(data.conversationId, user.userId, 'message:new', savedMessage);

              // Dispatch privacy-preserving push notifications to offline partner devices
              notificationService
                .notifyNewMessage(
                  data.conversationId,
                  user.userId,
                  savedMessage.id,
                  savedMessage.sequence_number
                )
                .catch(() => {});
            }
          } catch (err) {
            logger.error({ err, messageId: data.id }, 'Failed to process incoming message:send event');
            if (callback) callback({ success: false, error: 'Failed to deliver message' });
          }
        }
      );

      // Handle delivery & read receipts
      socket.on(
        'message:ack',
        async (
          data: { messageId: string; conversationId: string; status: 'delivered' | 'read' },
          ack?: (res: unknown) => void
        ) => {
          try {
            if (
              !data?.messageId ||
              !data?.conversationId ||
              (data.status !== 'delivered' && data.status !== 'read')
            ) {
              if (ack) ack({ success: false, error: 'Invalid acknowledgement payload' });
              return;
            }

            const isMember = await this.verifyMembership(data.conversationId, user.userId);
            if (!isMember) {
              if (ack) ack({ success: false, error: 'Unauthorized conversation access' });
              return;
            }

            await pool.query(
              `UPDATE messages
               SET delivery_status = $1
               WHERE id = $2 AND conversation_id = $3 AND sender_id != $4 AND delivery_status != 'read';`,
              [data.status, data.messageId, data.conversationId, user.userId]
            );

            // Notify conversation
            this.io?.to(`conv:${data.conversationId}`).emit('message:status', {
              messageId: data.messageId,
              conversationId: data.conversationId,
              status: data.status,
            });
            if (ack) ack({ success: true });
          } catch (err) {
            logger.warn({ err }, 'Failed to process message:ack');
            if (ack) ack({ success: false, error: 'Failed to process acknowledgement' });
          }
        }
      );

      // Handle missed messages synchronization on reconnect
      socket.on(
        'sync:messages',
        async (
          data: { conversationId: string; sinceSequence: number; limit?: number },
          ack?: (res: unknown) => void
        ) => {
          try {
            const isMember = await this.verifyMembership(data.conversationId, user.userId);
            if (!isMember) {
              if (ack) ack({ success: false, error: 'Unauthorized' });
              return;
            }

            const limit = Math.min(data.limit ?? 50, 100);
            const messagesRes = await pool.query(
              `SELECT id, conversation_id, sender_id, sender_device_id, sequence_number,
                      envelope_type, payload, client_timestamp, server_timestamp, delivery_status
               FROM messages
               WHERE conversation_id = $1 AND sequence_number > $2
               ORDER BY sequence_number ASC
               LIMIT $3;`,
              [data.conversationId, data.sinceSequence, limit]
            );

            if (ack) {
              ack({
                success: true,
                messages: messagesRes.rows,
              });
            }
          } catch (err) {
            if (ack) ack({ success: false, error: 'Sync failed' });
          }
        }
      );

      socket.on('disconnect', () => {
        logger.debug({ userId: user.userId, socketId: socket.id }, 'User disconnected from socket');
      });
    });

    return this.io;
  }

  private async verifyMembership(conversationId: string, userId: string): Promise<boolean> {
    const res = await pool.query(
      'SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2;',
      [conversationId, userId]
    );
    return res.rows.length > 0;
  }

  private async broadcastToConversationPartners(
    conversationId: string,
    senderId: string,
    event: string,
    data: unknown
  ): Promise<void> {
    const res = await pool.query<{ user_id: string }>(
      'SELECT user_id FROM conversation_members WHERE conversation_id = $1 AND user_id != $2;',
      [conversationId, senderId]
    );

    for (const row of res.rows) {
      this.io?.to(`user:${row.user_id}`).emit(event, data);
    }
  }

  private async persistMessage(
    senderId: string,
    senderDeviceId: string,
    data: ClientMessagePayload
  ) {
    return withTransaction(async (client) => {
      // Check for idempotent duplicate submission
      const existingRes = await client.query(
        'SELECT * FROM messages WHERE id = $1;',
        [data.id]
      );
      if (existingRes.rows.length > 0) {
        return existingRes.rows[0];
      }

      // Increment sequence atomically
      const seqRes = await client.query<{ current_sequence: string }>(
        `INSERT INTO conversation_sequences (conversation_id, current_sequence)
         VALUES ($1, 1)
         ON CONFLICT (conversation_id)
         DO UPDATE SET current_sequence = conversation_sequences.current_sequence + 1
         RETURNING current_sequence;`,
        [data.conversationId]
      );
      const sequenceNumber = Number(seqRes.rows[0].current_sequence);

      // Insert message
      const msgRes = await client.query(
        `INSERT INTO messages (
           id, conversation_id, sender_id, sender_device_id, sequence_number,
           envelope_type, payload, client_timestamp, delivery_status
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, 'sent')
         RETURNING *;`,
        [
          data.id,
          data.conversationId,
          senderId,
          senderDeviceId,
          sequenceNumber,
          data.envelopeType ?? 'text',
          data.payload,
          data.clientTimestamp,
        ]
      );

      // Update conversation updated_at
      await client.query('UPDATE conversations SET updated_at = NOW() WHERE id = $1;', [
        data.conversationId,
      ]);

      return msgRes.rows[0];
    });
  }

  getIo(): Server | null {
    return this.io;
  }
}

export const socketGateway = new SocketGateway();
