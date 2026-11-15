import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createApp } from '../src/app/app.js';
import { closeDatabasePool } from '../src/database/index.js';

describe('Centralized Error and 404 Handling', () => {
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

  test('GET non-existent endpoint returns 404 with NotFoundError', async () => {
    const res = await fetch(`${baseUrl}/api/v1/non-existent-route`);
    assert.equal(res.status, 404);

    const body = (await res.json()) as { success: boolean; error: { code: string; message: string } };
    assert.equal(body.success, false);
    assert.equal(body.error.code, 'NotFoundError');
    assert.match(body.error.message, /Endpoint not found/);
  });

  test('GET planned modules return 200 with module status', async () => {
    const res = await fetch(`${baseUrl}/api/v1/key-bundles`);
    assert.equal(res.status, 200);

    const body = (await res.json()) as { module: string; status: string };
    assert.equal(body.module, 'key-bundles');
    assert.equal(body.status, 'planned_phase_4');
  });
});
