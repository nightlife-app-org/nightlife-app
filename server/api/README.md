# Nightlife API

NestJS 12 (ESM) + TypeORM + PostgreSQL/PostGIS. See the root README for setup.

## Scripts

| Script | What it does |
| --- | --- |
| `npm run start:dev` | Watch mode on :3000, Swagger UI at `/api/docs` |
| `npm run build` | Compile to `dist/` |
| `npm run migration:run` / `migration:revert` | Apply or roll back migrations (needs a build) |
| `npm run seed` | Sample data for local development (refuses in production) |
| `npm test` | Unit tests (Vitest) |
| `npm run test:e2e` | API tests against a throwaway database on `DATABASE_URL`'s server |
| `npm run lint` / `typecheck` | oxlint and tsc |

## Layout

```
src/
  config/       env schema (zod); the app refuses to boot with bad config
  database/     TypeORM options, snake_case naming, migrations, seed
  auth/         register/login/refresh/logout, scrypt hashing, global JWT + roles guards
  users/        /me, account deletion
  venues/       venues, members (owner/staff), opening hours, PostGIS search
  events/       events per venue, public feed with cursor pagination
  health/       /api/v1/health
```

## Conventions

- Every route needs a valid access token unless marked `@Public()`.
- Schema changes go through migrations only (`synchronize` is off everywhere).
- Public ids are UUIDs; lists use keyset cursors (`nextCursor`).
