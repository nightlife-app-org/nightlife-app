// Ticketing end to end with a fake payment gateway standing in for Stripe.
import type { INestApplication } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { DataSource } from 'typeorm';
import { hashTicketCode } from '../src/ticketing/venue-tools.service.js';
import { AppModule } from '../src/app.module.js';
import { configureApp } from '../src/app.setup.js';
import {
  PAYMENTS_GATEWAY,
  type CreateCheckoutInput,
  type PaymentEvent,
  type PaymentsGateway,
} from '../src/payments/payments.gateway.js';

class FakeGateway implements PaymentsGateway {
  enabled = true;
  checkouts: CreateCheckoutInput[] = [];
  refunds: string[] = [];
  async createCheckout(input: CreateCheckoutInput) {
    this.checkouts.push(input);
    return {
      id: `cs_${input.orderId}`,
      url: `https://checkout.test/${input.orderId}`,
    };
  }
  async refund(pi: string) {
    this.refunds.push(pi);
  }
  async createConnectedAccount() {
    return 'acct_test_1';
  }
  async createOnboardingLink() {
    return 'https://connect.test/onboard';
  }
  parseWebhook(raw: Buffer, signature?: string): PaymentEvent {
    if (signature !== 'test-signature') throw new Error('bad signature');
    return JSON.parse(raw.toString()) as PaymentEvent;
  }
}

const dbName = process.env.E2E_DB_NAME!;

describe('Ticketing (e2e)', () => {
  let app: INestApplication;
  let http: ReturnType<typeof request>;
  let db: DataSource;
  let admin: DataSource;
  const gateway = new FakeGateway();

  const register = async (email: string, dateOfBirth = '1995-05-05') => {
    const res = await http
      .post('/api/v1/auth/register')
      .send({
        email,
        password: 'a-good-password',
        displayName: email,
        dateOfBirth,
      })
      .expect(201);
    return res.body.accessToken as string;
  };
  const auth = (t: string) => ({ authorization: `Bearer ${t}` });
  const webhook = (event: PaymentEvent, signature = 'test-signature') =>
    http
      .post('/api/v1/webhooks/stripe')
      .set('stripe-signature', signature)
      .set('content-type', 'application/json')
      .send(JSON.stringify(event));

  beforeAll(async () => {
    admin = new DataSource({
      type: 'postgres',
      url: process.env.E2E_SERVER_URL,
    });
    await admin.initialize();
    await admin.query(`CREATE DATABASE ${dbName}`);
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(PAYMENTS_GATEWAY)
      .useValue(gateway)
      .compile();
    app = moduleRef.createNestApplication({ rawBody: true });
    configureApp(app);
    await app.init();
    db = app.get(DataSource);
    await db.runMigrations();
    http = request(app.getHttpServer());
  });

  afterAll(async () => {
    await app?.close();
    await admin?.query(`DROP DATABASE IF EXISTS ${dbName}`);
    await admin?.destroy();
  });

  it('sells free and paid tickets, checks guests in, and refunds', async () => {
    // --- setup: approved venue with a published event tomorrow
    const owner = await register('owner@t.dev');
    const buyer = await register('buyer@t.dev');
    const other = await register('other@t.dev');
    const adminRow = await db.query(
      `INSERT INTO users (email, password_hash, display_name, date_of_birth, role)
       VALUES ('admin@t.dev', 'x', 'Admin', '1990-01-01', 'admin') RETURNING id`,
    );
    const adminToken = await app
      .get(JwtService)
      .signAsync({ sub: adminRow[0].id, role: 'admin', typ: 'access' });

    const venue = await http
      .post('/api/v1/venues')
      .set(auth(owner))
      .send({
        name: 'Ticket Club',
        address: 'Av. 1',
        city: 'Asunción',
        countryCode: 'PY',
        timezone: 'America/Asuncion',
        latitude: -25.28,
        longitude: -57.61,
      })
      .expect(201);
    const venueId = venue.body.id;
    await http
      .patch(`/api/v1/venues/${venueId}/status`)
      .set(auth(adminToken))
      .send({ status: 'approved' })
      .expect(200);
    const startsAt = new Date(Date.now() + 86_400_000);
    const event = await http
      .post(`/api/v1/venues/${venueId}/events`)
      .set(auth(owner))
      .send({
        title: 'Launch Party',
        startsAt,
        endsAt: new Date(startsAt.getTime() + 6 * 3_600_000),
        status: 'published',
      })
      .expect(201);
    const eventId = event.body.id;

    // --- ticket types
    await http
      .post(`/api/v1/events/${eventId}/tiers`)
      .set(auth(other))
      .send({ name: 'Nope', price: 0, currency: 'PYG', capacity: 1 })
      .expect(403);
    const free = await http
      .post(`/api/v1/events/${eventId}/tiers`)
      .set(auth(owner))
      .send({
        name: 'Free RSVP',
        price: 0,
        currency: 'pyg',
        capacity: 2,
        maxPerOrder: 2,
      })
      .expect(201);
    const general = await http
      .post(`/api/v1/events/${eventId}/tiers`)
      .set(auth(owner))
      .send({
        name: 'General',
        price: 50000,
        currency: 'PYG',
        capacity: 3,
        sortOrder: 1,
      })
      .expect(201);
    const tiers = await http.get(`/api/v1/events/${eventId}/tiers`).expect(200);
    expect(tiers.body.map((t: { name: string }) => t.name)).toEqual([
      'Free RSVP',
      'General',
    ]);
    expect(tiers.body[1]).toMatchObject({
      price: 50000,
      available: 3,
      status: 'on_sale',
    });

    // --- free order confirms immediately, then the tier is sold out
    await http
      .post('/api/v1/orders')
      .send({ eventId, items: [{ tierId: free.body.id, quantity: 1 }] })
      .expect(401);
    const freeOrder = await http
      .post('/api/v1/orders')
      .set(auth(buyer))
      .send({ eventId, items: [{ tierId: free.body.id, quantity: 2 }] })
      .expect(201);
    expect(freeOrder.body).toMatchObject({
      checkoutUrl: null,
      order: { status: 'paid', total: 0 },
    });
    await http
      .post('/api/v1/orders')
      .set(auth(other))
      .send({ eventId, items: [{ tierId: free.body.id, quantity: 1 }] })
      .expect(409);

    // --- paid tickets need the venue's payout account first
    const paidItems = {
      eventId,
      items: [{ tierId: general.body.id, quantity: 2 }],
    };
    await http
      .post('/api/v1/orders')
      .set(auth(buyer))
      .send(paidItems)
      .expect(409);
    await http
      .post(`/api/v1/venues/${venueId}/payouts/onboarding`)
      .set(auth(buyer))
      .expect(403);
    const link = await http
      .post(`/api/v1/venues/${venueId}/payouts/onboarding`)
      .set(auth(owner))
      .expect(200);
    expect(link.body.url).toBe('https://connect.test/onboard');
    await webhook({
      type: 'account.updated',
      accountId: 'acct_test_1',
      chargesEnabled: true,
    }).expect(200);
    const payouts = await http
      .get(`/api/v1/venues/${venueId}/payouts`)
      .set(auth(owner))
      .expect(200);
    expect(payouts.body).toMatchObject({
      connected: true,
      chargesEnabled: true,
    });

    // --- paid order: held, sent to checkout with the platform fee
    const paid = await http
      .post('/api/v1/orders')
      .set(auth(buyer))
      .send(paidItems)
      .expect(201);
    expect(paid.body.checkoutUrl).toBe(
      `https://checkout.test/${paid.body.order.id}`,
    );
    expect(paid.body.order).toMatchObject({
      status: 'pending',
      subtotal: 100000,
      fee: 5000,
      total: 105000,
    });
    const sent = gateway.checkouts.at(-1)!;
    expect(sent).toMatchObject({
      currency: 'PYG',
      feeAmount: 5000,
      destinationAccountId: 'acct_test_1',
    });
    expect(sent.lines[0]).toMatchObject({ unitAmount: 50000, quantity: 2 });

    // Only one General ticket is left while the hold lasts.
    await http
      .post('/api/v1/orders')
      .set(auth(other))
      .send({ eventId, items: [{ tierId: general.body.id, quantity: 2 }] })
      .expect(409);

    // --- webhook confirms payment; replaying it changes nothing
    const completed: PaymentEvent = {
      type: 'checkout.completed',
      sessionId: `cs_${paid.body.order.id}`,
      orderId: paid.body.order.id,
      paymentIntentId: 'pi_test_1',
    };
    await webhook(completed, 'forged').expect(500);
    await webhook(completed).expect(200);
    await webhook(completed).expect(200);
    const order = await http
      .get(`/api/v1/orders/${paid.body.order.id}`)
      .set(auth(buyer))
      .expect(200);
    expect(order.body.status).toBe('paid');
    await http
      .get(`/api/v1/orders/${paid.body.order.id}`)
      .set(auth(other))
      .expect(404);

    const mine = await http
      .get('/api/v1/me/tickets')
      .set(auth(buyer))
      .expect(200);
    expect(mine.body).toHaveLength(4);
    expect(mine.body[0]).toMatchObject({
      eventTitle: 'Launch Party',
      venueName: 'Ticket Club',
      status: 'valid',
    });

    // --- door check-in
    const code = mine.body.find(
      (t: { tierName: string }) => t.tierName === 'General',
    ).code;
    const scan = (token: string, c: string) =>
      http
        .post(`/api/v1/events/${eventId}/check-ins`)
        .set(auth(token))
        .send({ code: c });
    await scan(other, code).expect(403);
    expect((await scan(owner, code).expect(200)).body).toMatchObject({
      result: 'admitted',
      tierName: 'General',
    });
    expect((await scan(owner, code).expect(200)).body.result).toBe(
      'already_checked_in',
    );
    expect((await scan(owner, 'not-a-real-code').expect(200)).body.result).toBe(
      'not_found',
    );
    const stats = await http
      .get(`/api/v1/events/${eventId}/door-stats`)
      .set(auth(owner))
      .expect(200);
    expect(stats.body).toEqual({ issued: 4, checkedIn: 1 });

    // --- venue tools: offline door list, sync, dashboard
    const doorList = await http
      .get(`/api/v1/events/${eventId}/door-list`)
      .set(auth(owner))
      .expect(200);
    expect(doorList.body.tickets).toHaveLength(4);
    expect(JSON.stringify(doorList.body)).not.toContain(code);
    expect(
      doorList.body.tickets.filter(
        (t: { codeHash: string }) => t.codeHash === hashTicketCode(code),
      ),
    ).toMatchObject([{ status: 'checked_in', tierName: 'General' }]);
    await http
      .get(`/api/v1/events/${eventId}/door-list`)
      .set(auth(other))
      .expect(403);

    const offlineCode = mine.body.find(
      (t: { code: string; tierName: string }) =>
        t.tierName === 'General' && t.code !== code,
    ).code;
    const synced = await http
      .post(`/api/v1/events/${eventId}/check-ins/sync`)
      .set(auth(owner))
      .send({ codes: [offlineCode, code, 'zzzzzzzzzz'] })
      .expect(200);
    expect(
      synced.body.results.map((r: { result: string }) => r.result),
    ).toEqual(['admitted', 'already_checked_in', 'not_found']);

    const dashboard = await http
      .get(`/api/v1/venues/${venueId}/manage/events`)
      .set(auth(owner))
      .expect(200);
    expect(dashboard.body[0]).toMatchObject({
      id: eventId,
      stats: {
        issued: 4,
        checkedIn: 2,
        sales: [{ currency: 'PYG', gross: 100000, orders: 2 }],
      },
    });
    await http
      .get(`/api/v1/venues/${venueId}/manage/events?scope=past`)
      .set(auth(owner))
      .expect(200)
      .expect([]);
    await http
      .get(`/api/v1/venues/${venueId}/manage/events`)
      .set(auth(other))
      .expect(403);

    const staffTiers = await http
      .get(`/api/v1/events/${eventId}/tiers`)
      .set(auth(owner))
      .expect(200);
    expect(staffTiers.body[1]).toMatchObject({ capacity: 3, sold: 2 });
    const publicTiers = await http.get(`/api/v1/events/${eventId}/tiers`);
    expect(publicTiers.body[1].sold).toBeUndefined();

    const myVenues = await http
      .get('/api/v1/venues/mine')
      .set(auth(owner))
      .expect(200);
    expect(myVenues.body).toMatchObject([{ id: venueId, myRole: 'owner' }]);

    // --- an abandoned checkout gives its ticket back
    const abandoned = await http
      .post('/api/v1/orders')
      .set(auth(other))
      .send({ eventId, items: [{ tierId: general.body.id, quantity: 1 }] })
      .expect(201);
    let tierNow = (await http.get(`/api/v1/events/${eventId}/tiers`)).body[1];
    expect(tierNow.available).toBe(0);
    await webhook({
      type: 'checkout.expired',
      sessionId: `cs_${abandoned.body.order.id}`,
      orderId: abandoned.body.order.id,
    }).expect(200);
    tierNow = (await http.get(`/api/v1/events/${eventId}/tiers`)).body[1];
    expect(tierNow.available).toBe(1);

    // --- refund by the venue owner voids tickets and restocks
    await http
      .post(`/api/v1/orders/${paid.body.order.id}/refund`)
      .set(auth(buyer))
      .expect(403);
    const refunded = await http
      .post(`/api/v1/orders/${paid.body.order.id}/refund`)
      .set(auth(owner))
      .expect(200);
    expect(refunded.body.status).toBe('refunded');
    expect(gateway.refunds).toEqual(['pi_test_1']);
    tierNow = (await http.get(`/api/v1/events/${eventId}/tiers`)).body[1];
    expect(tierNow.available).toBe(3);
    const after = await http
      .get('/api/v1/me/tickets')
      .set(auth(buyer))
      .expect(200);
    expect(after.body).toHaveLength(2); // the free RSVPs remain

    // --- age limits apply at purchase
    await http
      .patch(`/api/v1/events/${eventId}`)
      .set(auth(owner))
      .send({ minAge: 21 })
      .expect(200);
    const nineteen = new Date();
    nineteen.setFullYear(nineteen.getFullYear() - 19);
    const young = await register(
      'young@t.dev',
      nineteen.toISOString().slice(0, 10),
    );
    await http
      .post('/api/v1/orders')
      .set(auth(young))
      .send({ eventId, items: [{ tierId: general.body.id, quantity: 1 }] })
      .expect(403);
  });

  it('serves the checkout return page', async () => {
    const res = await http
      .get('/api/v1/checkout/return?result=success')
      .expect(200);
    expect(res.headers['content-type']).toContain('text/html');
    expect(res.text).toContain('nightlife://app/tickets');
  });
});
