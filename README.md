# Nightlife

Discover what's on tonight, explore clubs and bars, and (soon) buy tickets and get in with a QR code. Venues get a dashboard to publish events and sell entry.

This repo holds the mobile app and the API. The full modernization, commercial-readiness and redesign plan (phases, scope, risks) is summarised in [docs/ROADMAP.md](docs/ROADMAP.md).

## Stack

| Part | Tech |
| --- | --- |
| Mobile (`mobile/`) | Flutter 3.50 / Dart 3.14, Riverpod 3, go_router, Dio, Material UI package, dark-first design system |
| API (`server/api/`) | NestJS 12 (ESM), TypeORM + migrations, PostgreSQL 17 + PostGIS, JWT auth with refresh tokens, OpenAPI docs |
| Tooling | Docker, docker compose, GitHub Actions CI, Dependabot |

## Quick start

### 1. Database and API

```bash
docker compose up -d db                 # Postgres + PostGIS on :5432
cd server/api
cp .env.example .env
npm ci
npm run build && npm run migration:run  # create the schema
npm run seed                            # sample venues and events (Asunción)
npm run start:dev                       # http://localhost:3000, docs at /api/docs
```

Or run everything in containers: `docker compose up --build`.

Seeded logins (dev only): `admin@nightlife.dev` and `owner@nightlife.dev`, password `nightlife-dev-password`.

### 2. Mobile app

```bash
cd mobile
flutter pub get
flutter run                                    # Android emulator uses 10.0.2.2:3000
flutter run --dart-define=API_BASE_URL=https://api.example.com
```

## Tests

```bash
cd server/api && npm test && npm run test:e2e   # e2e needs the database running
cd mobile && flutter analyze && flutter test
```

## API overview (v1)

| Method | Path | Who |
| --- | --- | --- |
| POST | `/api/v1/auth/register`, `/auth/login`, `/auth/refresh` | Public (18+ check on register) |
| POST | `/api/v1/auth/logout` | Signed in (revokes all refresh tokens) |
| GET / DELETE | `/api/v1/me` | Signed in (DELETE = account deletion) |
| GET | `/api/v1/venues` (`q`, `city`, `genres`, `lat`/`lng`/`radiusKm`, cursor) | Public, approved venues only |
| GET | `/api/v1/venues/:idOrSlug`, `/venues/mine` | Public / members |
| POST, PATCH | `/api/v1/venues`, `/venues/:id` | Any user applies (pending); owners edit |
| PATCH | `/api/v1/venues/:id/status` | Admin approves or suspends |
| GET | `/api/v1/events` (`from`, `to`, `city`, `venueId`, `genres`, near, cursor), `/events/:id` | Public, published only |
| POST, PATCH | `/api/v1/venues/:venueId/events`, `/events/:id` | Venue owners and staff |
| GET | `/api/v1/health` | Public |

## Workflow

Trunk-based: short-lived branches into `main`, every PR runs CI (typecheck, lint, unit + e2e tests, Docker build for the API; format, analyze and tests for the app).
