import { Request, Response } from 'express';
import { checkDatabaseHealth } from '../../database/index.js';

export async function getLiveness(_req: Request, res: Response): Promise<void> {
  res.status(200).json({
    status: 'ok',
    service: 'VO Chat Backend',
    uptime: process.uptime(),
    timestamp: new Date().toISOString(),
    version: '1.0.0',
  });
}

export async function getReadiness(_req: Request, res: Response): Promise<void> {
  const dbHealth = await checkDatabaseHealth();

  const isReady = dbHealth.isHealthy;
  const statusCode = isReady ? 200 : 503;

  res.status(statusCode).json({
    status: isReady ? 'ready' : 'not_ready',
    timestamp: new Date().toISOString(),
    checks: {
      database: {
        status: dbHealth.isHealthy ? 'up' : 'down',
        ...(dbHealth.latencyMs !== undefined ? { latencyMs: dbHealth.latencyMs } : {}),
        ...(dbHealth.error ? { error: dbHealth.error } : {}),
      },
    },
  });
}
