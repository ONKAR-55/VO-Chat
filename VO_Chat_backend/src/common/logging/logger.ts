import pino from 'pino';
import { env } from '../../config/index.js';

export const logger = pino({
  level: env.LOG_LEVEL,
  redact: {
    paths: [
      'req.headers.authorization',
      'req.headers.cookie',
      'req.body.password',
      'req.body.token',
      'req.body.privateKey',
      'req.body.preKey',
      'req.body.secret',
      'req.body.plaintext',
      'req.body.pin',
      'password',
      'token',
      'secret',
      'privateKey',
      'authorization',
      'cookie',
    ],
    censor: '[REDACTED]',
  },
  timestamp: pino.stdTimeFunctions.isoTime,
  formatters: {
    level(label) {
      return { level: label };
    },
  },
});
