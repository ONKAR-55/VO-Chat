import http from 'node:http';
import { app } from './app/app.js';
import { env } from './config/index.js';
import { logger } from './common/logging/index.js';
import { closeDatabasePool } from './database/index.js';
import { socketGateway } from './realtime/index.js';

export function startServer(): http.Server {
  const server = http.createServer(app);

  // Initialize realtime Socket.IO transport
  socketGateway.initialize(server);

  server.listen(env.PORT, env.HOST, () => {
    logger.info(
      {
        port: env.PORT,
        host: env.HOST,
        env: env.NODE_ENV,
        prefix: env.API_PREFIX,
      },
      `VO Chat Backend server running at http://${env.HOST}:${env.PORT}${env.API_PREFIX}`
    );
  });

  const shutdown = async (signal: string) => {
    logger.info(`Received ${signal}. Starting graceful shutdown...`);

    server.close(async (err) => {
      if (err) {
        logger.error({ err }, 'Error during HTTP server close');
        process.exit(1);
      }

      try {
        await closeDatabasePool();
        logger.info('Graceful shutdown completed successfully');
        process.exit(0);
      } catch (dbErr) {
        logger.error({ err: dbErr }, 'Error closing database pool during shutdown');
        process.exit(1);
      }
    });

    // Force shutdown after timeout if pending connections hang
    setTimeout(() => {
      logger.error('Forced shutdown due to timeout');
      process.exit(1);
    }, 10000).unref();
  };

  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));

  process.on('uncaughtException', (err) => {
    logger.fatal({ err }, 'Uncaught Exception detected');
    shutdown('uncaughtException');
  });

  process.on('unhandledRejection', (reason) => {
    logger.fatal({ reason }, 'Unhandled Rejection detected');
    shutdown('unhandledRejection');
  });

  return server;
}

if (process.env.NODE_ENV !== 'test') {
  startServer();
}
