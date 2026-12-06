import './instrument.js';
import { Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module.js';
import { configureApp } from './app.setup.js';
import type { Env } from './config/env.js';

// rawBody: Stripe webhook signatures are computed over the exact bytes.
const app = await NestFactory.create(AppModule, { rawBody: true });
configureApp(app);
const port = app
  .get<ConfigService<Env, true>>(ConfigService)
  .get('PORT', { infer: true });
await app.listen(port, '0.0.0.0');
new Logger('Bootstrap').log(`API listening on :${port} (docs at /api/docs)`);
