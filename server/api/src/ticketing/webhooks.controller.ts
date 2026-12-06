import {
  BadRequestException,
  Controller,
  Headers,
  HttpCode,
  Inject,
  Logger,
  Post,
  Req,
  type RawBodyRequest,
} from '@nestjs/common';
import { ApiExcludeController } from '@nestjs/swagger';
import { SkipThrottle } from '@nestjs/throttler';
import type { Request } from 'express';
import { Public } from '../auth/decorators.js';
import {
  PAYMENTS_GATEWAY,
  type PaymentsGateway,
} from '../payments/payments.gateway.js';
import { OrdersService } from './orders.service.js';
import { PayoutsService } from './payouts.service.js';

/** Stripe → us. Signature-verified; every handler is idempotent. */
@ApiExcludeController()
@Public()
@SkipThrottle()
@Controller({ path: 'webhooks', version: '1' })
export class WebhooksController {
  private readonly log = new Logger(WebhooksController.name);

  constructor(
    @Inject(PAYMENTS_GATEWAY) private readonly payments: PaymentsGateway,
    private readonly orders: OrdersService,
    private readonly payouts: PayoutsService,
  ) {}

  @Post('stripe')
  @HttpCode(200)
  async stripe(
    @Req() req: RawBodyRequest<Request>,
    @Headers('stripe-signature') signature?: string,
  ): Promise<{ received: true }> {
    if (!req.rawBody) throw new BadRequestException('Missing body');
    const event = this.payments.parseWebhook(req.rawBody, signature);
    switch (event.type) {
      case 'checkout.completed':
        await this.orders.markPaid(event.orderId, event.paymentIntentId);
        break;
      case 'checkout.expired':
        await this.orders.markExpired(event.orderId);
        break;
      case 'account.updated':
        await this.payouts.setChargesEnabled(
          event.accountId,
          event.chargesEnabled,
        );
        break;
      case 'ignored':
        this.log.debug(`Ignored Stripe event ${event.providerType}`);
    }
    return { received: true };
  }
}
