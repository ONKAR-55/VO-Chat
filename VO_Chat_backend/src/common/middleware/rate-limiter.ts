import { Request, Response, NextFunction } from 'express';
import { AppError } from '../errors/index.js';

interface RateLimitRecord {
  count: number;
  resetAt: number;
}

export function createRateLimiter(options: { windowMs: number; maxAttempts: number }) {
  const store = new Map<string, RateLimitRecord>();

  // Periodically clean expired records
  setInterval(() => {
    const now = Date.now();
    for (const [key, record] of store.entries()) {
      if (record.resetAt <= now) {
        store.delete(key);
      }
    }
  }, options.windowMs).unref();

  return (req: Request, _res: Response, next: NextFunction): void => {
    const ip = req.ip || req.socket.remoteAddress || 'unknown';
    const key = `${req.path}:${ip}`;
    const now = Date.now();

    const record = store.get(key);

    if (!record || record.resetAt <= now) {
      store.set(key, { count: 1, resetAt: now + options.windowMs });
      return next();
    }

    if (record.count >= options.maxAttempts) {
      const retryAfterSec = Math.ceil((record.resetAt - now) / 1000);
      return next(
        new AppError(
          `Too many attempts. Please try again after ${retryAfterSec} seconds.`,
          429,
          true,
          { retryAfterSeconds: retryAfterSec }
        )
      );
    }

    record.count++;
    next();
  };
}

export const authRateLimiter = createRateLimiter({
  windowMs: 60 * 1000, // 1 minute
  maxAttempts: 10,     // 10 requests per minute
});

export const searchRateLimiter = createRateLimiter({
  windowMs: 60 * 1000, // 1 minute
  maxAttempts: 30,     // 30 search queries per minute to prevent enumeration scraping (CR-004)
});

export const apiRateLimiter = createRateLimiter({
  windowMs: 60 * 1000, // 1 minute
  maxAttempts: 120,    // General API abuse protection per IP
});
