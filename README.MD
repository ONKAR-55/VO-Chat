# VO Chat

> **Privacy-first, end-to-end encrypted messaging with Secure Chat Visibility (SCV).**

VO Chat is a cross-platform messaging application for Android and iOS designed around privacy and security. Its defining feature, **Secure Chat Visibility (SCV)**, ensures protected conversation content remains concealed until explicitly authenticated on the local device via biometrics or secure credentials.

---

## Architecture Overview

```
VO Chat/
├── docx/                        # Architecture, PRD, Security & Phase Plan (PWD)
├── docs/                        # Engineering guides and API specs
│   ├── DEVELOPMENT.md           # Setup, build, test, and workflow guide
│   └── ...
├── VO_Chat_backend/             # Node.js + Express + TypeScript modular monolith
│   ├── src/                     # Config, common middlewares, database, and feature modules
│   ├── migrations/              # Versioned PostgreSQL migrations
│   ├── tests/                   # Automated backend integration tests
│   └── docker-compose.yml       # Local PostgreSQL service
└── VO_Chat_Flutter_Application/ # Flutter cross-platform mobile client
    ├── lib/
    │   ├── app/                 # Router, themes, and application entry
    │   ├── core/                # DI, network, errors, platform, and privacy logger
    │   ├── features/            # Feature-oriented modules (Auth, SCV, Messaging, etc.)
    │   └── data/                # Local/remote data abstractions
    └── test/                    # Unit and widget test suite
```

---

## Getting Started

Refer to [docs/DEVELOPMENT.md](file:///e:/Android_Development/VO%20Chat/docs/DEVELOPMENT.md) for complete instructions on environment setup, local database configuration, running tests, and executing builds.

### Quick Start: Backend
```bash
cd VO_Chat_backend
npm install
npm test
npm run dev
```

### Quick Start: Mobile
```bash
cd VO_Chat_Flutter_Application
flutter pub get
flutter test
flutter run
```

---

## Phase Status

- **Phase 0 (Project Baseline):** Completed. PRD, Architecture, and Security Design baselines established.
- **Phase 1 (Development Foundation):** In Review / Ready for Gate Approval.
  - Modular backend with privacy-safe logging, Zod validation, health checks, and migration runner.
  - Feature-oriented Flutter architecture with GoRouter, GetIt DI, dynamic theming, and reusable UI components.
  - CI workflow configured with automated linting and test execution.
- **Phase 2 (Identity & Device Management):** Next up following Phase 1 approval.
