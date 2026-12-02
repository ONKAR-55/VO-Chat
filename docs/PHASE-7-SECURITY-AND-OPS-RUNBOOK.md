# Phase 7: Reliability, Security Hardening & Operations Runbook

## 1. Security Hardening Summary

### Authentication & OTP Verification (CR-001)
- **Strict Production Token Enforcement:** [crypto.ts](file:///e:/Android_Development/VO%20Chat/VO_Chat_backend/src/common/auth/crypto.ts) rejects mock/test tokens whenever `NODE_ENV=production`. Mock OTP tokens are restricted strictly to `NODE_ENV=test` (or `development` with explicit `ALLOW_DEV_MOCK_OTP=true`).
- **Cryptographic Verification:** Supabase JWTs are verified either by HMAC-SHA256 signature verification (`SUPABASE_JWT_SECRET`) using constant-time comparison or authoritatively against Supabase's `/auth/v1/user` endpoint. Unverified base64 JWT payload decoding is never trusted.
- **Mobile Fail-Closed Guard:** [supabase_auth_service.dart](file:///e:/Android_Development/VO%20Chat/VO_Chat_Flutter_Application/lib/core/services/supabase_auth_service.dart) removes hardcoded bypass OTP codes (`123456`/`000000`) and fails closed with `StateError` if Supabase credentials are missing in `Environment.prod`.

### Configuration & Transport Security
- **Startup Secret Guards:** [env.ts](file:///e:/Android_Development/VO%20Chat/VO_Chat_backend/src/config/env.ts) rejects default development values for `JWT_SECRET`, `PHONE_ENCRYPTION_KEY`, and `PHONE_HASH_PEPPER`, as well as `ALLOW_DEV_MOCK_OTP=true`, when `NODE_ENV=production`.
- **TLS & Proxy Hardening:** `DB_SSL_REJECT_UNAUTHORIZED` defaults to `true` when `DB_SSL=true`. `app.set('trust proxy', 1)` is enabled in [app.ts](file:///e:/Android_Development/VO%20Chat/VO_Chat_backend/src/app/app.ts) for accurate IP rate limiting behind reverse proxies, and `cors` disables `credentials` when `CORS_ORIGIN=*`.

### Authorization, Rate Limiting & Data Privacy
- **Socket Authorization:** [socket-gateway.ts](file:///e:/Android_Development/VO%20Chat/VO_Chat_backend/src/realtime/socket-gateway.ts) checks `verifyMembership` on `conversation:join`, `message:send`, `sync:messages`, and `message:ack`, and verifies session expiration in the handshake middleware.
- **Rate Limiting:**
  - `authRateLimiter`: 10 req/min on `/auth/register`, `/auth/login`, `/auth/refresh`, `/users/change-password`, `/users/change-phone`.
  - `searchRateLimiter`: 30 req/min on `/users/search` (CR-004).
  - `apiRateLimiter`: 120 req/min baseline across `/api/v1`.
- **Zero-Plaintext Logging & Redaction:** Pino redacts passwords, tokens, Supabase tokens, phone numbers, push tokens, and key material; mobile push tokens are masked in logs and persisted via `SecureAuthLocalDataSource`.

---

## 2. Production Environment Requirements

Before deploying `VO_Chat_backend` (`NODE_ENV=production`):
1. Set unique 256-bit+ secrets:
   - `JWT_SECRET`
   - `PHONE_ENCRYPTION_KEY`
   - `PHONE_HASH_PEPPER`
   - `SUPABASE_JWT_SECRET` (and/or `SUPABASE_URL` + `SUPABASE_ANON_KEY`)
2. Set explicit `CORS_ORIGIN` (comma-separated allowed origins, not `*`).
3. Configure PostgreSQL TLS (`DB_SSL=true`, `DB_SSL_REJECT_UNAUTHORIZED=true`).
4. Configure `FIREBASE_SERVICE_ACCOUNT_JSON` to enable `FcmPushProvider` (`fcm-v1`) instead of `MockPushProvider`.
5. Place backend behind HTTPS/WSS TLS termination (Nginx, Cloudflare, or cloud load balancer).

---

## 3. Database Backup, Restore & Migration Rollback Procedures

### Automated Logical Backup (`pg_dump`)
```bash
pg_dump "$DATABASE_URL" --format=custom --no-owner --no-privileges --file="vo_chat_$(date +%Y%m%d_%H%M%S).dump"
```
- Encrypt backup artifacts at rest (e.g., KMS-encrypted S3 bucket or GPG) because backups contain `phone_number_encrypted` and `phone_number_hash`. Never store `PHONE_ENCRYPTION_KEY` or `PHONE_HASH_PEPPER` alongside database backups.

### Verified Restore (`pg_restore`)
```bash
pg_restore --dbname="$TARGET_DATABASE_URL" --clean --if-exists --no-owner --no-privileges vo_chat_YYYYMMDD_HHMMSS.dump
```
After restore, validate readiness and schema state:
1. Check `SELECT name, applied_at FROM schema_migrations ORDER BY id;`
2. Verify `/ready` returns HTTP `200` (`database.status === "up"`).

### Migration Rollback Strategy (`001`–`006`)
Migrations in `VO_Chat_backend/migrations/` execute inside PostgreSQL transactions (`withTransaction` in `src/database/migrate.ts`), so partial failures roll back automatically.
If an applied migration must be reverted manually:
1. **Restore from pre-migration snapshot** (preferred in production to avoid data loss).
2. **Forward-fix / manual revert sequence** (e.g., for `006_encrypted_phones_and_blocked_users.sql`):
   - `DROP TABLE IF EXISTS blocked_users;`
   - `DROP INDEX IF EXISTS idx_users_phone_hash;`
   - Remove the migration entry from `schema_migrations` only after schema state matches.

---

## 4. Monitoring, Alerting & Incident Response Runbook

### Health & Monitoring Endpoints
- **Liveness:** `GET /health` -> HTTP `200` (`status: ok`, `uptime`)
- **Readiness:** `GET /ready` -> HTTP `200` when PostgreSQL responds; HTTP `503` if DB is unreachable.
- **Push Provider Status:** `GET /api/v1/notifications/status` reports active provider (`fcm-v1` vs `mock`).

### Alert Thresholds (Recommended)
- `GET /ready` non-200 for > 30s -> Page on-call (DB outage).
- HTTP `5xx` rate > 1% over 5 minutes -> Alert engineering.
- Spike in `429` responses on `/auth/*` or `/users/search` -> Potential credential stuffing or phone enumeration attempt.

### Incident Response: Suspected Token or Device Compromise
1. **Single Device Compromise:** User revokes device via `DELETE /api/v1/devices/:deviceId` (sets `is_active = FALSE`, clears `push_token`, revokes all device `sessions`).
2. **Account-Wide Compromise:** User or admin invokes `POST /api/v1/auth/revoke-all` (`UPDATE sessions SET is_revoked = TRUE WHERE user_id = $1`), immediately rejecting existing JWTs and Socket.IO connections on next check.
3. **Server Signing Key Compromise:** Rotate `JWT_SECRET` in `.env` and restart backend instances (invalidates all active access tokens immediately; users re-authenticate).
