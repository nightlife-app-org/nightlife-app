// Loaded before anything else (node --import ./dist/instrument.js) so Sentry
// can instrument http, express and pg. A no-op unless SENTRY_DSN is set.
import './load-env.js';
import * as Sentry from '@sentry/nestjs';

if (process.env.SENTRY_DSN) {
  Sentry.init({
    dsn: process.env.SENTRY_DSN,
    environment: process.env.SENTRY_ENVIRONMENT ?? process.env.NODE_ENV,
    release: process.env.SENTRY_RELEASE,
    tracesSampleRate: Number(process.env.SENTRY_TRACES_SAMPLE_RATE ?? 0.1),
    // Send stack traces only: no user info, cookies, headers (tokens), bodies
    // (passwords) or query strings (user location).
    dataCollection: {
      userInfo: false,
      cookies: false,
      httpHeaders: false,
      httpBodies: [],
      urlQueryParams: false,
    },
  });
}
