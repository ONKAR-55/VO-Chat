import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/app/app.js';
import { closeDatabasePool } from '../src/database/index.js';

describe('Health and Readiness Endpoints', () => {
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

  test('GET /health returns 200 with service info', async () => {
    const res = await fetch(`${baseUrl}/health`);
    assert.equal(res.status, 200);

    const body = (await res.json()) as Record<string, unknown>;
    assert.equal(body.status, 'ok');
    assert.equal(body.service, 'VO Chat Backend');
    assert.equal(typeof body.uptime, 'number');
    assert.equal(body.version, '1.0.0');
  });

  test('GET /api/v1/health returns 200 under versioned prefix', async () => {
    const res = await fetch(`${baseUrl}/api/v1/health`);
    assert.equal(res.status, 200);

    const body = (await res.json()) as Record<string, unknown>;
    assert.equal(body.status, 'ok');
  });

  test('GET /ready returns status response with database check', async () => {
    const res = await fetch(`${baseUrl}/ready`);
    // Depending on whether local Postgres is up, response is 200 (ready) or 503 (not_ready)
    assert.ok(res.status === 200 || res.status === 503);

    const body = (await res.json()) as Record<string, unknown>;
    assert.ok(body.status === 'ready' || body.status === 'not_ready');
    assert.ok(typeof body.checks === 'object' && body.checks !== null);
  });
});
