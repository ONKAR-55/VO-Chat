import pg from 'pg';
import { env } from '../config/index.js';
import { logger } from '../common/logging/index.js';

const { Pool } = pg;

const shouldUseSsl =
  env.DB_SSL ||
  Boolean(
    env.DATABASE_URL &&
      (env.DATABASE_URL.includes('supabase.') || env.DATABASE_URL.includes('sslmode='))
  );

const sslCa = env.DB_SSL_CA
  ? env.DB_SSL_CA.includes('BEGIN CERTIFICATE')
    ? env.DB_SSL_CA.replace(/\\n/g, '\n')
    : Buffer.from(env.DB_SSL_CA, 'base64').toString('utf8')
  : undefined;

const sslConfig = shouldUseSsl
  ? {
      rejectUnauthorized: env.DB_SSL_REJECT_UNAUTHORIZED,
      ...(sslCa ? { ca: sslCa } : {}),
    }
  : false;

const sanitizeConnectionString = (rawUrl: string): string => {
  if (env.DB_SSL_REJECT_UNAUTHORIZED) return rawUrl;
  try {
    const parsed = new URL(rawUrl);
    parsed.searchParams.delete('sslmode');
    return parsed.toString();
  } catch {
    return rawUrl;
  }
};

const poolConfig: pg.PoolConfig = env.DATABASE_URL
  ? {
      connectionString: sanitizeConnectionString(env.DATABASE_URL),
      ssl: sslConfig,
      max: env.DB_POOL_MAX,
      idleTimeoutMillis: env.DB_POOL_IDLE_TIMEOUT_MS,
      connectionTimeoutMillis: env.DB_POOL_CONNECTION_TIMEOUT_MS,
    }
  : {
      host: env.DB_HOST,
      port: env.DB_PORT,
      user: env.DB_USER,
      password: env.DB_PASSWORD,
      database: env.DB_NAME,
      ssl: sslConfig,
      max: env.DB_POOL_MAX,
      idleTimeoutMillis: env.DB_POOL_IDLE_TIMEOUT_MS,
      connectionTimeoutMillis: env.DB_POOL_CONNECTION_TIMEOUT_MS,
    };

export const pool = new Pool(poolConfig);

pool.on('error', (err) => {
  logger.error({ err }, 'Unexpected error on idle PostgreSQL client');
});

export async function query<T extends pg.QueryResultRow = pg.QueryResultRow>(
  text: string,
  params?: unknown[]
): Promise<pg.QueryResult<T>> {
  const start = Date.now();
  const res = await pool.query<T>(text, params);
  const duration = Date.now() - start;
  logger.debug({ text, duration, rows: res.rowCount }, 'Executed PostgreSQL query');
  return res;
}

export async function withTransaction<T>(
  callback: (client: pg.PoolClient) => Promise<T>
): Promise<T> {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await callback(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

export async function checkDatabaseHealth(): Promise<{
  isHealthy: boolean;
  latencyMs?: number;
  error?: string;
}> {
  const start = Date.now();
  try {
    await pool.query('SELECT 1 AS health_check');
    const latencyMs = Date.now() - start;
    return { isHealthy: true, latencyMs };
  } catch (err) {
    const error = err instanceof Error ? err.message : String(err);
    return { isHealthy: false, error };
  }
}

export async function closeDatabasePool(): Promise<void> {
  await pool.end();
  logger.info('PostgreSQL connection pool closed');
}
