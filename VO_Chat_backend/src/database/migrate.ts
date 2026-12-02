import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { pool, withTransaction, closeDatabasePool } from './index.js';
import { logger } from '../common/logging/index.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

async function resolveMigrationsDir(customDir?: string): Promise<string> {
  if (customDir) return customDir;
  const candidates = [
    path.resolve(__dirname, '../../migrations'),
    path.resolve(__dirname, '../../../migrations'),
    path.resolve(process.cwd(), 'migrations'),
  ];
  for (const candidate of candidates) {
    try {
      await fs.access(candidate);
      return candidate;
    } catch {
      // Try next candidate
    }
  }
  return candidates[0];
}

export async function runMigrations(migrationsDir?: string): Promise<{
  applied: string[];
  skipped: string[];
}> {
  const dir = await resolveMigrationsDir(migrationsDir);

  logger.info({ dir }, 'Starting database migrations');

  // Ensure migrations directory exists
  try {
    await fs.access(dir);
  } catch {
    logger.warn({ dir }, 'Migrations directory does not exist. Creating it.');
    await fs.mkdir(dir, { recursive: true });
    return { applied: [], skipped: [] };
  }

  // Ensure schema_migrations table exists
  await pool.query(`
    CREATE TABLE IF NOT EXISTS schema_migrations (
      id SERIAL PRIMARY KEY,
      name VARCHAR(255) NOT NULL UNIQUE,
      applied_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
    );
  `);

  // Get applied migrations
  const { rows } = await pool.query<{ name: string }>(
    'SELECT name FROM schema_migrations ORDER BY id ASC;'
  );
  const appliedSet = new Set(rows.map((r) => r.name));

  // Read migration files
  const files = await fs.readdir(dir);
  const sqlFiles = files.filter((f) => f.endsWith('.sql')).sort();

  const applied: string[] = [];
  const skipped: string[] = [];

  for (const file of sqlFiles) {
    if (appliedSet.has(file)) {
      skipped.push(file);
      continue;
    }

    const filePath = path.join(dir, file);
    const sql = await fs.readFile(filePath, 'utf-8');

    logger.info(`Applying migration: ${file}`);

    await withTransaction(async (client) => {
      await client.query(sql);
      await client.query('INSERT INTO schema_migrations (name) VALUES ($1);', [file]);
    });

    applied.push(file);
    logger.info(`Successfully applied migration: ${file}`);
  }

  logger.info(
    { total: sqlFiles.length, applied: applied.length, skipped: skipped.length },
    'Database migrations complete'
  );

  return { applied, skipped };
}

// Allow direct CLI execution: node/tsx migrate.ts
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  runMigrations()
    .then((result) => {
      console.log('Migrations result:', result);
      return closeDatabasePool();
    })
    .catch((err) => {
      console.error('Migration failed:', err);
      process.exit(1);
    });
}
