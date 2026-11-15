import { Server as HttpServer } from 'node:http';
import { logger } from '../common/logging/index.js';

export interface RealtimeGateway {
  initialize(httpServer: HttpServer): void;
  broadcast(event: string, data: unknown): void;
  sendToUser(userId: string, event: string, data: unknown): void;
  sendToDevice(deviceId: string, event: string, data: unknown): void;
}

export class DefaultRealtimeGateway implements RealtimeGateway {
  private server: HttpServer | null = null;

  initialize(httpServer: HttpServer): void {
    this.server = httpServer;
    logger.info('Realtime gateway initialized (skeleton ready for Socket.IO integration)');
  }

  broadcast(event: string, data: unknown): void {
    logger.debug({ event, data }, 'Broadcasting realtime event');
  }

  sendToUser(userId: string, event: string, data: unknown): void {
    logger.debug({ userId, event, data }, 'Sending realtime event to user');
  }

  sendToDevice(deviceId: string, event: string, data: unknown): void {
    logger.debug({ deviceId, event, data }, 'Sending realtime event to device');
  }
}

export const realtimeGateway = new DefaultRealtimeGateway();
