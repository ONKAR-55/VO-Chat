import dotenv from 'dotenv';
import { z } from 'zod';

// Load environment variables from .env file if available
dotenv.config();

const DEFAULT_DEV_JWT_SECRET = 'vo-chat-default-dev-secret-key-32-chars!';
const DEFAULT_DEV_PHONE_ENC_KEY = 'vo-chat-dev-phone-encryption-key-32b!';
const DEFAULT_DEV_PHONE_PEPPER = 'vo-chat-dev-phone-pepper-secret-32b!';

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
  DB_SSL_REJECT_UNAUTHORIZED: z
    .string()
    .default('true')
    .transform((val) => val !== 'false'),
  DB_SSL_CA: z.string().optional(),
  DB_POOL_MAX: z.coerce.number().int().positive().default(20),
  DB_POOL_IDLE_TIMEOUT_MS: z.coerce.number().int().positive().default(30000),
  DB_POOL_CONNECTION_TIMEOUT_MS: z.coerce.number().int().positive().default(10000),
  
  // Auth & Token Security
  JWT_SECRET: z.string().min(16).default(DEFAULT_DEV_JWT_SECRET),
  ACCESS_TOKEN_EXPIRY_SECONDS: z.coerce.number().int().positive().default(900), // 15 mins
  REFRESH_TOKEN_EXPIRY_DAYS: z.coerce.number().int().positive().default(30),   // 30 days

  // CR-002: At-rest phone encryption & deterministic lookup pepper
  PHONE_ENCRYPTION_KEY: z.string().min(16).default(DEFAULT_DEV_PHONE_ENC_KEY),
  PHONE_HASH_PEPPER: z.string().min(16).default(DEFAULT_DEV_PHONE_PEPPER),

  // Supabase Integration (Optional / Configurable)
  SUPABASE_URL: z.string().optional(),
  SUPABASE_ANON_KEY: z.string().optional(),
  SUPABASE_PUBLISHABLE_KEY: z.string().optional(),
  SUPABASE_SERVICE_ROLE_KEY: z.string().optional(),
  SUPABASE_JWT_SECRET: z.string().optional(),
  ALLOW_DEV_MOCK_OTP: z
    .string()
    .default('false')
    .transform((val) => val === 'true'),

  // Firebase FCM HTTP v1 Service Account JSON or Secret File path (for production push)
  FIREBASE_SERVICE_ACCOUNT_JSON: z.string().optional(),
  FIREBASE_SERVICE_ACCOUNT_PATH: z.string().optional(),
}).superRefine((data, ctx) => {
  if (data.NODE_ENV === 'production') {
    if (data.JWT_SECRET === DEFAULT_DEV_JWT_SECRET) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['JWT_SECRET'],
        message: 'Default JWT_SECRET is forbidden in production',
      });
    }
    if (data.PHONE_ENCRYPTION_KEY === DEFAULT_DEV_PHONE_ENC_KEY) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['PHONE_ENCRYPTION_KEY'],
        message: 'Default PHONE_ENCRYPTION_KEY is forbidden in production',
      });
    }
    if (data.PHONE_HASH_PEPPER === DEFAULT_DEV_PHONE_PEPPER) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['PHONE_HASH_PEPPER'],
        message: 'Default PHONE_HASH_PEPPER is forbidden in production',
      });
    }
    if (data.ALLOW_DEV_MOCK_OTP) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['ALLOW_DEV_MOCK_OTP'],
        message: 'ALLOW_DEV_MOCK_OTP cannot be enabled in production',
      });
    }
  }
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
