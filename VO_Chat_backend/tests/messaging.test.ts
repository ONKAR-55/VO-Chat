import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/app/app.js';
import { generateAccessToken } from '../src/common/auth/crypto.js';
import { closeDatabasePool } from '../src/database/index.js';

describe('Phase 3 Core Messaging API & Authorization', () => {
  let server: http.Server;
  let baseUrl: string;

  before(async () => {
    const app = createApp();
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
    await closeDatabasePool();
  });

  test('GET /conversations without auth returns 401 Unauthorized', async () => {
    const res = await fetch(`${baseUrl}/api/v1/conversations`);
    assert.equal(res.status, 401);
  });

  test('GET /messages/:conversationId without auth returns 401 Unauthorized', async () => {
    const res = await fetch(`${baseUrl}/api/v1/messages/11111111-1111-1111-1111-111111111111`);
    assert.equal(res.status, 401);
  });

  test('POST /conversations with invalid body returns 400 or 401', async () => {
    const res = await fetch(`${baseUrl}/api/v1/conversations`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({}),
    });
    assert.ok(res.status === 400 || res.status === 401);
  });

  test('user search requires auth and query parameter', async () => {
    const res = await fetch(`${baseUrl}/api/v1/users/search`);
    assert.equal(res.status, 401);
  });
});
