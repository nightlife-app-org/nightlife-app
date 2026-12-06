import {
  Logger,
  Module,
  type OnModuleDestroy,
  type OnModuleInit,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import type { Env } from '../config/env.js';
import { Event } from '../events/event.entity.js';
import { PAYMENTS_GATEWAY } from '../payments/payments.gateway.js';
import { StripeGateway } from '../payments/stripe.gateway.js';
import { Venue } from '../venues/entities/venue.entity.js';
import { VenuesModule } from '../venues/venues.module.js';
import { TicketTier } from './entities/ticket-tier.entity.js';
import { OrdersService } from './orders.service.js';
import { PayoutsService } from './payouts.service.js';
import { ReturnPagesController } from './return-pages.controller.js';
import { TicketingController } from './ticketing.controller.js';
import { TicketsService } from './tickets.service.js';
import { TiersService } from './tiers.service.js';
import { VenueToolsService } from './venue-tools.service.js';
import { WebhooksController } from './webhooks.controller.js';

@Module({
  imports: [TypeOrmModule.forFeature([TicketTier, Event, Venue]), VenuesModule],
  controllers: [TicketingController, WebhooksController, ReturnPagesController],
  providers: [
    TiersService,
    OrdersService,
    TicketsService,
    PayoutsService,
    VenueToolsService,
    {
      provide: PAYMENTS_GATEWAY,
      inject: [ConfigService],
      useFactory: (config: ConfigService<Env, true>) =>
        new StripeGateway(
          config.get('STRIPE_SECRET_KEY', { infer: true }),
          config.get('STRIPE_WEBHOOK_SECRET', { infer: true }),
        ),
    },
  ],
})
export class TicketingModule implements OnModuleInit, OnModuleDestroy {
  private timer?: NodeJS.Timeout;
  private readonly log = new Logger(TicketingModule.name);

  constructor(
    private readonly orders: OrdersService,
    private readonly config: ConfigService<Env, true>,
  ) {}

  /** Backstop for missed expiry webhooks: free stale holds every minute. */
  onModuleInit() {
    if (this.config.get('NODE_ENV', { infer: true }) === 'test') return;
    this.timer = setInterval(() => {
      this.orders
        .sweepExpired()
        .then((n) => n && this.log.log(`Released ${n} expired order holds`))
        .catch((e: unknown) =>
          this.log.error('Expiry sweep failed', e as Error),
        );
    }, 60_000);
    this.timer.unref();
  }

  onModuleDestroy() {
    if (this.timer) clearInterval(this.timer);
  }
}
