import { pinoHttp } from 'pino-http';
import { logger } from '../logging/index.js';

export const requestLogger = pinoHttp({
  logger,
  autoLogging: {
    ignore: (req) => {
      // Don't clutter logs with frequent health check calls
      return req.url?.endsWith('/health') || req.url?.endsWith('/ready') || false;
    },
  },
  customLogLevel: (_req, res, err) => {
    if (res.statusCode >= 500 || err) return 'error';
    if (res.statusCode >= 400) return 'warn';
    return 'info';
  },
});
