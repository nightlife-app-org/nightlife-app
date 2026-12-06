import { Catch } from '@nestjs/common';
import { SentryGlobalFilter } from '@sentry/nestjs/setup';

/**
 * Reports unhandled errors (not 4xx HttpExceptions) to Sentry when SENTRY_DSN
 * is set, then answers like Nest's default filter. The empty constructor lets
 * Nest resolve the HTTP adapter through BaseExceptionFilter's own injection.
 */
@Catch()
export class SentryExceptionFilter extends SentryGlobalFilter {
  constructor() {
    super();
  }
}
