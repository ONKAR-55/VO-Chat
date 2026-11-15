import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import express from 'express';
import { z } from 'zod';
import { validateRequest } from '../src/common/validation/index.js';
import { errorHandler } from '../src/common/middleware/index.js';

describe('Request Validation Middleware', () => {
  let server: http.Server;
  let baseUrl: string;

  before(async () => {
    const app = express();
    app.use(express.json());

    const testSchema = z.object({
      phoneNumber: z.string().min(10, 'Phone number must have at least 10 digits'),
      deviceId: z.string().uuid('Device ID must be a valid UUID'),
    });

    app.post('/test-validate', validateRequest({ body: testSchema }), (req, res) => {
      res.json({ success: true, data: req.body });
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

  test('valid payload passes validation', async () => {
    const payload = {
      phoneNumber: '+12345678901',
      deviceId: 'a1b2c3d4-e5f6-4a5b-8c9d-0e1f2a3b4c5d',
    };

    const res = await fetch(`${baseUrl}/test-validate`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });

    assert.equal(res.status, 200);
    const body = (await res.json()) as { success: boolean; data: typeof payload };
    assert.equal(body.success, true);
    assert.equal(body.data.phoneNumber, payload.phoneNumber);
  });

  test('invalid payload fails validation with 422', async () => {
    const payload = {
      phoneNumber: '123', // too short
      deviceId: 'not-a-uuid',
    };

    const res = await fetch(`${baseUrl}/test-validate`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });

    assert.equal(res.status, 422);
    const body = (await res.json()) as { success: boolean; error: { code: string; details: unknown[] } };
    assert.equal(body.success, false);
    assert.equal(body.error.code, 'ValidationError');
    assert.ok(Array.isArray(body.error.details));
    assert.equal(body.error.details.length, 2);
  });
});
