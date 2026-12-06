# Roadmap

Full plan: [Nightlife App: Modernization, Commercial Readiness and Redesign Plan](https://claude.ai/artifact/5422jPKV8RHNLPUv68DoQU) (Dec 2026).

| Phase | Weeks | Scope | Gate to next phase | Status |
| --- | --- | --- | --- | --- |
| 0. Foundation | 1–3 | Clean repo, upgrade Flutter and NestJS, CI, Docker, staging; user and venue interviews; launch city and brand name | Stack builds green in CI, staging live | Done in code; staging blueprint ready to create; research pending |
| 1. Design system and core API | 4–9 | Figma design system and prototype tested with 5 users; auth and roles, venues, events, PostGIS search, OpenAPI client | Prototype validated, API spec frozen | API foundations and app design system started |
| 2. Consumer app MVP | 10–16 | Tonight, Explore, map, venue and event pages, saved, push, offline cache, analytics, Sentry | Internal testers use it for a full weekend | In progress: screens, map with near-me, offline Tonight feed, Sentry done; push, analytics pending |
| 3. Ticketing and venue tools | 17–23 | Stripe Connect, checkout, QR tickets, wallet passes, refunds; venue dashboard, offline door scanner, admin console | End-to-end test purchases and payouts pass | In progress: tiers, orders with stock holds, Stripe Checkout + Connect (test mode), webhooks, refunds, QR tickets offline, check-in, in-app venue tools (events, ticket types, sales, payouts) and offline door scanner done; wallet passes, admin console, web dashboard pending; needs Stripe account |
| 4. Beta and launch | 24–28 | Closed beta with 10–20 venues, legal pages, security review, store submission, launch in one city | — | Not started |

## Open decisions

- Launch city and languages (seed data assumes Asunción, Spanish + English)
- Product name and brand (app ids are placeholders: `app.nightlife.nightlife`)
- Identity provider: keep the built-in email/password auth, or move to Firebase Auth / Supabase Auth
- Web dashboard for venues (Next.js or Flutter web). Venue tools currently live in the mobile app, which covers the door and day-to-day event setup
- Payments processor availability in the launch country
