import { z } from 'zod';

const bool = z
  .enum(['true', 'false', '1', '0'])
  .transform((v) => v === 'true' || v === '1');

export const envSchema = z.object({
  NODE_ENV: z
    .enum(['development', 'test', 'staging', 'production'])
    .default('development'),
  PORT: z.coerce.number().int().positive().default(3000),
  DATABASE_URL: z.url(),
  DATABASE_SSL: bool.default(false),
  CORS_ORIGINS: z
    .string()
    .default('')
    .transform((v) =>
      v
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean),
    ),
  JWT_ACCESS_SECRET: z.string().min(32),
  JWT_REFRESH_SECRET: z.string().min(32),
  JWT_ACCESS_TTL_SECONDS: z.coerce.number().int().positive().default(900),
  JWT_REFRESH_TTL_SECONDS: z.coerce
    .number()
    .int()
    .positive()
    .default(60 * 60 * 24 * 30),
  MIN_AGE: z.coerce.number().int().min(0).default(18),
  SWAGGER_ENABLED: bool.optional(),
  SENTRY_DSN: z.preprocess(
    (v) => (v === '' ? undefined : v),
    z.url().optional(),
  ),
  SENTRY_TRACES_SAMPLE_RATE: z.coerce.number().min(0).max(1).default(0.1),
  /** Base URL the API is reachable at, for payment redirect pages. */
  PUBLIC_API_URL: z.url().default('http://localhost:3000'),
  /** Deep-link scheme of the mobile app (nightlife://tickets). */
  APP_SCHEME: z
    .string()
    .regex(/^[a-z][a-z0-9+.-]*$/)
    .default('nightlife'),
  STRIPE_SECRET_KEY: z.preprocess(
    (v) => (v === '' ? undefined : v),
    z.string().startsWith('sk_').optional(),
  ),
  STRIPE_WEBHOOK_SECRET: z.preprocess(
    (v) => (v === '' ? undefined : v),
    z.string().startsWith('whsec_').optional(),
  ),
  /** Buyer-paid platform fee, percent of the ticket subtotal. */
  PLATFORM_FEE_PERCENT: z.coerce.number().min(0).max(30).default(5),
  /** How long a pending order holds its tickets. Stripe's minimum is 30. */
  ORDER_HOLD_MINUTES: z.coerce.number().int().min(30).max(1440).default(30),
  THROTTLE_LIMIT: z.coerce.number().int().positive().default(120),
  THROTTLE_TTL_SECONDS: z.coerce.number().int().positive().default(60),
});

export type Env = z.infer<typeof envSchema>;

/** Used by ConfigModule: fails fast at boot with a readable message. */
export function validateEnv(raw: Record<string, unknown>): Env {
  const parsed = envSchema.safeParse(raw);
  if (!parsed.success) {
    const issues = parsed.error.issues
      .map((i) => `  - ${i.path.join('.')}: ${i.message}`)
      .join('\n');
    throw new Error(`Invalid environment configuration:\n${issues}`);
  }
  return parsed.data;
}
