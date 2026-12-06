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
| GET, POST | `/api/v1/events/:eventId/tiers`; PATCH `/tiers/:id` | Public list / venue owners and staff manage |
| POST | `/api/v1/orders` | Signed in. Holds stock for 30 min; free tiers confirm at once, paid ones return a Stripe Checkout URL |
| GET, POST | `/api/v1/orders/:id`, `/orders/:id/cancel` | Buyer |
| POST | `/api/v1/orders/:id/refund` | Venue owner or admin (refunds, voids tickets, restocks) |
| GET | `/api/v1/me/tickets` | Signed in (QR codes) |
| POST, GET | `/api/v1/events/:eventId/check-ins`, `/events/:eventId/door-stats` | Venue staff at the door |
| GET | `/api/v1/events/:eventId/door-list` | Venue staff. Hashed codes for offline scanning |
| POST | `/api/v1/events/:eventId/check-ins/sync` | Venue staff. Uploads scans made offline |
| GET | `/api/v1/venues/:id/manage/events?scope=upcoming\|past` | Venue staff. All events incl. drafts, with sold, checked-in and revenue |
| GET, POST | `/api/v1/venues/:id/payouts`, `/venues/:id/payouts/onboarding` | Venue owners (Stripe Connect Express) |
| POST | `/api/v1/webhooks/stripe` | Stripe only (signature checked) |
| GET | `/api/v1/health` | Public |

## Configuration

| Setting | Where | Purpose |
| --- | --- | --- |
| `SENTRY_DSN` | API env, app `--dart-define` | Error tracking; off when empty. No user info, headers, bodies or query strings are sent |
| `MAP_TILE_URL`, `MAP_TILES_DARK`, `MAP_ATTRIBUTION` | app `--dart-define` | Map tiles. The OpenStreetMap default is for development only; use a hosted dark style (Mapbox, Stadia, MapTiler) in production |
| `API_BASE_URL` | app `--dart-define` | API location |
| `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET` | API env | Paid tickets. Use test-mode keys (`sk_test_`, `whsec_`) until launch; empty = only free tickets |
| `PLATFORM_FEE_PERCENT`, `ORDER_HOLD_MINUTES` | API env | Service fee added on top of the ticket price (default 5%), and how long unpaid orders hold stock (min 30, Stripe's floor) |
| `PUBLIC_API_URL`, `APP_SCHEME` | API env | Where Stripe sends the browser back, and the deep link (`nightlife://app/...`) those pages open |

### Venue tools

Owners and staff get a **Venue tools** entry in Profile: their venues, payout setup, events with sales and door counts, new events (saved as drafts), ticket types, and a **door scanner**. The scanner checks each QR with the server and, when signal drops, keeps working from a downloaded door list that only holds SHA-256 hashes of ticket codes (a lost door phone can't be used to make tickets). Offline scans are queued on the device and uploaded when the connection returns. If two offline doors let the same ticket in, the scanner says so after sync.

### Ticketing

Money is charged on the platform's Stripe account and sent to the venue's connected Express account (destination charges), with the service fee kept as the application fee. Stock is reserved when the order is created, released when checkout expires or is cancelled, and tickets are only issued from the signed `checkout.session.completed` webhook. To try it locally: `stripe listen --forward-to localhost:3000/api/v1/webhooks/stripe`, put the printed `whsec_` and your `sk_test_` key in `.env`, onboard a seeded venue via `POST /venues/:id/payouts/onboarding`, and pay with card `4242 4242 4242 4242`. Seeded events have a free Guest list tier that works without any keys.

Stripe can only onboard and pay out to venues in [its supported countries](https://docs.stripe.com/connect/cross-border-payouts), which did not include Paraguay as of December 2026, so the payment provider sits behind a `PaymentsGateway` interface and can be swapped (for example to a local processor) without touching orders or tickets.

## Deployment

Staging runs on Render from [`render.yaml`](render.yaml): Postgres 17 with PostGIS and the API container. Create it once (Render dashboard, New, Blueprint, pick this repo); after that every push to `main` builds, runs migrations as a pre-deploy step, and deploys. JWT secrets are generated by Render; add `SENTRY_DSN` in the dashboard.

## Workflow

Trunk-based: short-lived branches into `main`, every PR runs CI (typecheck, lint, unit + e2e tests, Docker build for the API; format, analyze and tests for the app).
