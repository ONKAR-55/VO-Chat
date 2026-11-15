import dotenv from 'dotenv';
import { z } from 'zod';

// Load environment variables from .env file if available
dotenv.config();

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().positive().default(3000),
  HOST: z.string().default('0.0.0.0'),
  API_PREFIX: z.string().default('/api/v1'),
  CORS_ORIGIN: z.string().default('*'),
  LOG_LEVEL: z.enum(['fatal', 'error', 'warn', 'info', 'debug', 'trace', 'silent']).default('info'),
  DATABASE_URL: z.string().optional(),
  DB_HOST: z.string().default('localhost'),
  DB_PORT: z.coerce.number().int().positive().default(5432),
  DB_USER: z.string().default('vo_user'),
  DB_PASSWORD: z.string().default('vo_password'),
  DB_NAME: z.string().default('vo_chat'),
  DB_SSL: z
    .string()
    .default('false')
    .transform((val) => val === 'true'),
  DB_POOL_MAX: z.coerce.number().int().positive().default(20),
  DB_POOL_IDLE_TIMEOUT_MS: z.coerce.number().int().positive().default(30000),
  DB_POOL_CONNECTION_TIMEOUT_MS: z.coerce.number().int().positive().default(2000),
  
  // Auth & Token Security
  JWT_SECRET: z.string().min(16).default('vo-chat-default-dev-secret-key-32-chars!'),
  ACCESS_TOKEN_EXPIRY_SECONDS: z.coerce.number().int().positive().default(900), // 15 mins
  REFRESH_TOKEN_EXPIRY_DAYS: z.coerce.number().int().positive().default(30),   // 30 days

  // Supabase Integration (Optional / Configurable)
  SUPABASE_URL: z.string().optional(),
  SUPABASE_ANON_KEY: z.string().optional(),
  SUPABASE_PUBLISHABLE_KEY: z.string().optional(),
  SUPABASE_SERVICE_ROLE_KEY: z.string().optional(),
});

export type EnvConfig = z.infer<typeof envSchema>;

export function validateEnv(customEnv?: Record<string, unknown>): EnvConfig {
  const result = envSchema.safeParse(customEnv ?? process.env);
  if (!result.success) {
    const formatted = result.error.format();
    throw new Error(`Environment configuration error: ${JSON.stringify(formatted, null, 2)}`);
  }
  return result.data;
}

export const env = validateEnv();
