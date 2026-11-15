# VO Chat - Backend API Documentation

**Version:** 1.0.0 (Phase 1 Baseline)\
**Protocol:** HTTPS / WSS\
**Base Prefix:** `/api/v1`

---

## 1. Architectural Principles

1. **Server as a Relay:** The backend never receives, stores, or processes unencrypted message contents or client private keys.
2. **Privacy-Safe Observability:** Logs and diagnostics redact authentication tokens, cookie headers, passwords, and cryptographic keys.
3. **Fail-Closed Design:** Unauthenticated or unauthorized requests are rejected immediately.
4. **Strict Request Validation:** All inputs are validated via schemas (Zod) before reaching route handlers.

---

## 2. Standard Response Format

### Success Response
```json
{
  "success": true,
  "data": { ... }
}
```

### Error Response
```json
{
  "success": false,
  "error": {
    "code": "ValidationError",
    "message": "Request validation failed",
    "details": [
      {
        "field": "phoneNumber",
        "message": "Phone number must have at least 10 digits",
        "code": "too_small"
      }
    ]
  }
}
```

---

## 3. Endpoints Catalog

### Health & Monitoring

#### `GET /health` and `GET /api/v1/health`
Liveness probe checking process availability.
- **Response (200 OK):**
```json
{
  "status": "ok",
  "service": "VO Chat Backend",
  "uptime": 12.345,
  "timestamp": "2026-11-15T15:00:00.000Z",
  "version": "1.0.0"
}
```

#### `GET /ready` and `GET /api/v1/ready`
Readiness probe checking database connectivity.
- **Response (200 OK / 503 Service Unavailable):**
```json
{
  "status": "ready",
  "timestamp": "2026-11-15T15:00:00.000Z",
  "checks": {
    "database": {
      "status": "up",
      "latencyMs": 4
    }
  }
}
```

---

### Module Routes (Phase Skeletons)

| Route | Method | Target Phase | Description |
|---|---|---|---|
| `/api/v1/auth` | GET / POST | Phase 2 | User registration, login, token refresh, and session revocation |
| `/api/v1/users` | GET / PATCH | Phase 2 | Profile management and user discovery |
| `/api/v1/devices` | GET / POST / DELETE | Phase 2 | Device registration, device status, and device revocation |
| `/api/v1/key-bundles` | GET / POST | Phase 4 | Pre-key and cryptographic identity bundle distribution |
| `/api/v1/conversations` | GET / POST | Phase 3 | Conversation establishment and membership |
| `/api/v1/messages` | GET / POST | Phase 3 | Encrypted envelope submission and queue synchronization |
| `/api/v1/delivery` | POST | Phase 3 | Delivery acknowledgements and offline synchronization |
| `/api/v1/notifications` | POST | Phase 6 | Generic FCM / APNs notification dispatch |
