import {
  BadRequestException,
  ServiceUnavailableException,
} from '@nestjs/common';
import Stripe from 'stripe';
import type {
  CheckoutSessionRef,
  CreateCheckoutInput,
  PaymentEvent,
  PaymentsGateway,
} from './payments.gateway.js';

/**
 * Stripe Checkout with Connect destination charges: the buyer pays the
 * platform, Stripe transfers the ticket revenue to the venue's connected
 * account and keeps our fee as an application fee.
 */
export class StripeGateway implements PaymentsGateway {
  private readonly stripe: Stripe | null;

  constructor(
    secretKey: string | undefined,
    private readonly webhookSecret: string | undefined,
  ) {
    this.stripe = secretKey ? new Stripe(secretKey) : null;
  }

  get enabled(): boolean {
    return this.stripe !== null;
  }

  private client(): Stripe {
    if (!this.stripe) {
      throw new ServiceUnavailableException('Payments are not configured');
    }
    return this.stripe;
  }

  async createCheckout(
    input: CreateCheckoutInput,
  ): Promise<CheckoutSessionRef> {
    const session = await this.client().checkout.sessions.create(
      {
        mode: 'payment',
        client_reference_id: input.orderId,
        metadata: { orderId: input.orderId },
        customer_email: input.customerEmail,
        line_items: input.lines.map((l) => ({
          quantity: l.quantity,
          price_data: {
            currency: input.currency.toLowerCase(),
            unit_amount: l.unitAmount,
            product_data: {
              name: l.name,
              description: l.description || undefined,
            },
          },
        })),
        payment_intent_data: {
          application_fee_amount: input.feeAmount || undefined,
          transfer_data: { destination: input.destinationAccountId },
          metadata: { orderId: input.orderId },
        },
        expires_at: Math.floor(input.expiresAt.getTime() / 1000),
        success_url: input.successUrl,
        cancel_url: input.cancelUrl,
      },
      // Retrying the same order never creates a second session.
      { idempotencyKey: `checkout-${input.orderId}` },
    );
    if (!session.url) throw new Error('Stripe returned no checkout URL');
    return { id: session.id, url: session.url };
  }

  async refund(paymentIntentId: string): Promise<void> {
    await this.client().refunds.create(
      {
        payment_intent: paymentIntentId,
        reverse_transfer: true,
        refund_application_fee: true,
      },
      { idempotencyKey: `refund-${paymentIntentId}` },
    );
  }

  async createConnectedAccount(input: {
    email?: string;
    country: string;
    venueId: string;
  }): Promise<string> {
    const account = await this.client().accounts.create(
      {
        type: 'express',
        country: input.country,
        email: input.email,
        capabilities: {
          card_payments: { requested: true },
          transfers: { requested: true },
        },
        metadata: { venueId: input.venueId },
      },
      { idempotencyKey: `account-${input.venueId}` },
    );
    return account.id;
  }

  async createOnboardingLink(input: {
    accountId: string;
    refreshUrl: string;
    returnUrl: string;
  }): Promise<string> {
    const link = await this.client().accountLinks.create({
      account: input.accountId,
      type: 'account_onboarding',
      refresh_url: input.refreshUrl,
      return_url: input.returnUrl,
    });
    return link.url;
  }

  parseWebhook(rawBody: Buffer, signature: string | undefined): PaymentEvent {
    if (!this.webhookSecret) {
      throw new ServiceUnavailableException('Webhooks are not configured');
    }
    let event: Stripe.Event;
    try {
      event = this.client().webhooks.constructEvent(
        rawBody,
        signature ?? '',
        this.webhookSecret,
      );
    } catch {
      throw new BadRequestException('Invalid webhook signature');
    }
    return toPaymentEvent(event);
  }
}

export function toPaymentEvent(event: Stripe.Event): PaymentEvent {
  switch (event.type) {
    case 'checkout.session.completed':
    case 'checkout.session.async_payment_succeeded': {
      const s = event.data.object;
      // Delayed payment methods complete later via async_payment_succeeded.
      if (
        event.type === 'checkout.session.completed' &&
        s.payment_status !== 'paid'
      ) {
        return { type: 'ignored', providerType: event.type };
      }
      return {
        type: 'checkout.completed',
        sessionId: s.id,
        orderId: s.client_reference_id ?? s.metadata?.orderId ?? '',
        paymentIntentId:
          typeof s.payment_intent === 'string'
            ? s.payment_intent
            : (s.payment_intent?.id ?? null),
      };
    }
    case 'checkout.session.expired':
    case 'checkout.session.async_payment_failed': {
      const s = event.data.object;
      return {
        type: 'checkout.expired',
        sessionId: s.id,
        orderId: s.client_reference_id ?? s.metadata?.orderId ?? '',
      };
    }
    case 'account.updated':
      return {
        type: 'account.updated',
        accountId: event.data.object.id,
        chargesEnabled: event.data.object.charges_enabled,
      };
    default:
      return { type: 'ignored', providerType: event.type };
  }
}
