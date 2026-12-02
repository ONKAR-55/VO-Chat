import express, { Express } from 'express';
import { env } from '../config/index.js';
import {
  configureSecurityHeaders,
  configureCors,
  requestLogger,
  notFoundHandler,
  errorHandler,
} from '../common/middleware/index.js';
import { apiRateLimiter } from '../common/middleware/rate-limiter.js';
import { apiV1Router } from './routes.js';
import { healthRouter } from '../modules/health/index.js';

export function createApp(): Express {
  const app: Express = express();

  // Respect reverse proxy headers (X-Forwarded-For) for accurate rate limiting & IP logging
  app.set('trust proxy', 1);

  // Security headers & CORS
  app.use(configureSecurityHeaders);
  app.use(configureCors);

  // Body parsers with sensible payload limits
  app.use(express.json({ limit: '1mb' }));
  app.use(express.urlencoded({ extended: true, limit: '1mb' }));

  // Structured privacy-safe HTTP request logging
  app.use(requestLogger);

  // Root health endpoints for load balancer liveness probes
  app.use('/', healthRouter);

  // Versioned API routes with baseline abuse rate limiting
  app.use(env.API_PREFIX, apiRateLimiter, apiV1Router);

  // Catch-all 404 handler
  app.use(notFoundHandler);

  // Centralized error handler
  app.use(errorHandler);

  return app;
}

export const app = createApp();
