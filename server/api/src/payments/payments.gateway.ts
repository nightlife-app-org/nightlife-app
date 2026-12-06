/** What ticketing needs from a payment provider. Stripe is the real one. */
export interface CheckoutLine {
  name: string;
  description?: string;
  unitAmount: number; // provider units
  quantity: number;
}

export interface CreateCheckoutInput {
  orderId: string;
  currency: string;
  lines: CheckoutLine[];
  feeAmount: number; // provider units, kept by the platform
  destinationAccountId: string; // venue's connected account
  expiresAt: Date;
  successUrl: string;
  cancelUrl: string;
  customerEmail?: string;
}

export interface CheckoutSessionRef {
  id: string;
  url: string;
}

/** Normalised webhook events the app reacts to. */
export type PaymentEvent =
  | {
      type: 'checkout.completed';
      sessionId: string;
      orderId: string;
      paymentIntentId: string | null;
    }
  | { type: 'checkout.expired'; sessionId: string; orderId: string }
  | { type: 'account.updated'; accountId: string; chargesEnabled: boolean }
  | { type: 'ignored'; providerType: string };

export interface PaymentsGateway {
  readonly enabled: boolean;
  createCheckout(input: CreateCheckoutInput): Promise<CheckoutSessionRef>;
  refund(paymentIntentId: string): Promise<void>;
  createConnectedAccount(input: {
    email?: string;
    country: string;
    venueId: string;
  }): Promise<string>;
  createOnboardingLink(input: {
    accountId: string;
    refreshUrl: string;
    returnUrl: string;
  }): Promise<string>;
  parseWebhook(rawBody: Buffer, signature: string | undefined): PaymentEvent;
}

export const PAYMENTS_GATEWAY = Symbol('PAYMENTS_GATEWAY');
