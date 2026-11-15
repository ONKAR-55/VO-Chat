import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import express from 'express';
import { createRateLimiter } from '../src/common/middleware/rate-limiter.js';
import { errorHandler } from '../src/common/middleware/index.js';

describe('Authentication Rate Limiter Middleware', () => {
  let server: http.Server;
  let baseUrl: string;

  before(async () => {
    const app = express();
    const testLimiter = createRateLimiter({
      windowMs: 5000,
      maxAttempts: 3,
    });

    app.get('/test-rate-limit', testLimiter, (_req, res) => {
      res.json({ success: true });
    });

    app.use(errorHandler);

    server = http.createServer(app);
    await new Promise<void>((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        const addr = server.address();
        if (typeof addr === 'object' && addr !== null) {
          baseUrl = `http://127.0.0.1:${addr.port}`;
        }
        resolve();
      });
    });
  });

  after(async () => {
    await new Promise<void>((resolve) => server.close(() => resolve()));
  });

  test('allows requests up to max attempts then returns 429', async () => {
    // Attempt 1, 2, 3 should succeed
    for (let i = 0; i < 3; i++) {
      const res = await fetch(`${baseUrl}/test-rate-limit`);
      assert.equal(res.status, 200);
    }

    // Attempt 4 should be throttled
    const resThrottled = await fetch(`${baseUrl}/test-rate-limit`);
    assert.equal(resThrottled.status, 429);

    const body = (await resThrottled.json()) as { success: boolean; error: { message: string } };
    assert.equal(body.success, false);
    assert.match(body.error.message, /Too many attempts/);
  });
});
