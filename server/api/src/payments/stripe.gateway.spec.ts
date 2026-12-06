import Stripe from 'stripe';
import { StripeGateway } from './stripe.gateway.js';

const secret = 'whsec_test_secret';
const gateway = new StripeGateway('sk_test_placeholder', secret);
const signer = new Stripe('sk_test_placeholder');

const sign = (payload: string) =>
  signer.webhooks.generateTestHeaderString({ payload, secret });

const event = (type: string, object: Record<string, unknown>) =>
  JSON.stringify({ id: 'evt_1', object: 'event', type, data: { object } });

describe('StripeGateway.parseWebhook', () => {
  it('accepts a signed checkout completion', () => {
    const payload = event('checkout.session.completed', {
      id: 'cs_1',
      client_reference_id: 'order-1',
      payment_status: 'paid',
      payment_intent: 'pi_1',
    });
    expect(gateway.parseWebhook(Buffer.from(payload), sign(payload))).toEqual({
      type: 'checkout.completed',
      sessionId: 'cs_1',
      orderId: 'order-1',
      paymentIntentId: 'pi_1',
    });
  });

  it('waits for delayed payments to settle', () => {
    const payload = event('checkout.session.completed', {
      id: 'cs_1',
      client_reference_id: 'order-1',
      payment_status: 'unpaid',
    });
    expect(gateway.parseWebhook(Buffer.from(payload), sign(payload)).type).toBe(
      'ignored',
    );
  });

  it('maps expiry and account updates', () => {
    const expired = event('checkout.session.expired', {
      id: 'cs_2',
      client_reference_id: 'o2',
    });
    expect(
      gateway.parseWebhook(Buffer.from(expired), sign(expired)),
    ).toMatchObject({
      type: 'checkout.expired',
      orderId: 'o2',
    });
    const acct = event('account.updated', {
      id: 'acct_1',
      charges_enabled: true,
    });
    expect(gateway.parseWebhook(Buffer.from(acct), sign(acct))).toEqual({
      type: 'account.updated',
      accountId: 'acct_1',
      chargesEnabled: true,
    });
  });

  it('rejects a bad signature', () => {
    const payload = event('checkout.session.completed', { id: 'cs_1' });
    expect(() =>
      gateway.parseWebhook(Buffer.from(payload), 't=1,v1=bad'),
    ).toThrow('Invalid webhook signature');
  });

  it('reports itself disabled without a key', () => {
    expect(new StripeGateway(undefined, undefined).enabled).toBe(false);
  });
});
