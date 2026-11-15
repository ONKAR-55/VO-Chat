# VO Chat - Developer Setup & Engineering Guide

Welcome to the **VO Chat** engineering guide. This document contains setup instructions, architecture conventions, and development workflows for both the Flutter mobile client and the Node.js backend.

---

## 1. Prerequisites

- **Node.js**: v22.x or v26.x (LTS recommended)
- **Flutter SDK**: 3.47.x (Dart 3.13+)
- **PostgreSQL**: 15+ (local installation or via Docker)
- **Docker & Docker Compose** (optional, for local services)
- **Android Studio / Xcode** for mobile platform tools

---

## 2. Security & Secrets Policy

1. **No Secrets in Source Control**: Never commit `.env` files, production credentials, keystores, or private signing keys.
2. **Privacy-Safe Observability**: All logs scrub authorization headers, passwords, and cryptographic keys automatically.
3. **Fail Closed**: In-flight message encryption/decryption happens solely on devices. The backend functions as an authorized ciphertext relay.

---

## 3. Backend Development (`VO_Chat_backend/`)

### Setup & Installation
```bash
cd VO_Chat_backend
npm install
cp .env.example .env
```

### Local Database (PostgreSQL via Docker)
To start a local PostgreSQL container:
```bash
docker compose up -d postgres
```
Default connection string:
`postgresql://vo_user:vo_password@localhost:5432/vo_chat`

### Database Migrations
Run schema migrations against the configured database:
```bash
npm run migrate
```
Migration files reside in `migrations/` and execute sequentially in transactions.

### Running Backend in Development
```bash
npm run dev
```
The server will start at `http://localhost:3000/api/v1`.

### Verification & Testing
```bash
# Type check TypeScript without emitting files
npm run typecheck

# Run automated unit and integration tests
npm test

# Build production bundle
npm run build
```

---

## 4. Mobile Client Development (`VO_Chat_Flutter_Application/`)

### Setup & Dependencies
```bash
cd VO_Chat_Flutter_Application
flutter pub get
```

### Running Tests & Linter
```bash
# Analyze code for style and errors
flutter analyze

# Run unit and widget tests
flutter test
```

### Running on Device / Emulator
```bash
# Debug run with default dev environment
flutter run

# Debug run with custom backend API URL
flutter run --dart-define=VO_API_URL=http://10.0.2.2:3000/api/v1
```

### Building Debug Artifacts
```bash
# Android APK
flutter build apk --debug
```

---

## 5. Continuous Integration (CI)
GitHub Actions workflow is located at `.github/workflows/ci.yml`. It runs automatically on pull requests and pushes to `main` and `develop`, verifying:
- Backend: Typecheck, Build, and Unit Tests
- Mobile: Lint analysis (`flutter analyze`) and Tests (`flutter test`)
