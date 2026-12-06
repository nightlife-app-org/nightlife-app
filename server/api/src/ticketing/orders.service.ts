import { randomBytes } from 'node:crypto';
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectDataSource } from '@nestjs/typeorm';
import { DataSource, In, type EntityManager } from 'typeorm';
import { ageOn } from '../auth/age.js';
import type { AuthUser } from '../auth/decorators.js';
import type { Env } from '../config/env.js';
import { Event } from '../events/event.entity.js';
import {
  fromHundredths,
  platformFee,
  toHundredths,
  toStripeAmount,
} from '../payments/money.js';
import {
  PAYMENTS_GATEWAY,
  type PaymentsGateway,
} from '../payments/payments.gateway.js';
import { User } from '../users/user.entity.js';
import { Venue } from '../venues/entities/venue.entity.js';
import { VenuesService } from '../venues/venues.service.js';
import type { CreateOrderDto } from './dto/ticketing.dto.js';
import { OrderItem } from './entities/order-item.entity.js';
import { Order } from './entities/order.entity.js';
import { TicketTier } from './entities/ticket-tier.entity.js';
import { Ticket } from './entities/ticket.entity.js';

export function presentOrder(o: Order) {
  return {
    id: o.id,
    eventId: o.eventId,
    status: o.status,
    currency: o.currency,
    subtotal: Number(o.subtotal),
    fee: Number(o.fee),
    total: Number(o.total),
    expiresAt: o.expiresAt?.toISOString() ?? null,
    paidAt: o.paidAt?.toISOString() ?? null,
    items: (o.items ?? []).map((i) => ({
      tierId: i.tierId,
      quantity: i.quantity,
      unitPrice: Number(i.unitPrice),
    })),
  };
}
export type OrderView = ReturnType<typeof presentOrder>;

const newTicketCode = () => randomBytes(16).toString('base64url');

@Injectable()
export class OrdersService {
  private readonly log = new Logger(OrdersService.name);

  constructor(
    @InjectDataSource() private readonly db: DataSource,
    @Inject(PAYMENTS_GATEWAY) private readonly payments: PaymentsGateway,
    private readonly venues: VenuesService,
    private readonly config: ConfigService<Env, true>,
  ) {}

  /**
   * Holds the tickets and, for paid orders, opens a Stripe Checkout session.
   * Free orders are confirmed immediately.
   */
  async create(dto: CreateOrderDto, user: AuthUser) {
    const { event, venue, tiers } = await this.loadSellable(dto);
    await this.assertOldEnough(user.id, event.minAge ?? venue.minAge);

    const currency = tiers[0].currency;
    if (tiers.some((t) => t.currency !== currency)) {
      throw new BadRequestException(
        'All tickets in an order must use the same currency',
      );
    }
    const byId = new Map(tiers.map((t) => [t.id, t]));
    const subtotal = dto.items.reduce(
      (sum, i) => sum + toHundredths(byId.get(i.tierId)!.price) * i.quantity,
      0,
    );
    const fee = platformFee(
      subtotal,
      this.config.get('PLATFORM_FEE_PERCENT', { infer: true }),
      currency,
    );
    const isFree = subtotal === 0;

    if (!isFree) {
      if (!this.payments.enabled) {
        throw new ServiceUnavailableException(
          'Paid tickets are not available yet',
        );
      }
      if (!venue.stripeAccountId || !venue.chargesEnabled) {
        throw new ConflictException("This venue can't sell paid tickets yet");
      }
    }

    const holdMinutes = this.config.get('ORDER_HOLD_MINUTES', { infer: true });
    const order = await this.db.transaction(async (tx) => {
      await this.reserve(tx, dto.items);
      const created = await tx.save(
        tx.create(Order, {
          userId: user.id,
          eventId: event.id,
          currency,
          subtotal: fromHundredths(subtotal),
          fee: fromHundredths(fee),
          total: fromHundredths(subtotal + fee),
          status: 'pending',
          expiresAt: new Date(Date.now() + holdMinutes * 60_000),
          items: dto.items.map((i) =>
            tx.create(OrderItem, {
              tierId: i.tierId,
              quantity: i.quantity,
              unitPrice: byId.get(i.tierId)!.price,
            }),
          ),
        }),
      );
      if (isFree) await this.confirm(tx, created, null);
      return created;
    });

    if (isFree)
      return {
        order: presentOrder(await this.reload(order.id)),
        checkoutUrl: null,
      };

    try {
      const base = this.config.get('PUBLIC_API_URL', { infer: true });
      const session = await this.payments.createCheckout({
        orderId: order.id,
        currency,
        lines: dto.items.map((i) => {
          const tier = byId.get(i.tierId)!;
          return {
            name: `${event.title} · ${tier.name}`,
            description: tier.description,
            unitAmount: toStripeAmount(toHundredths(tier.price), currency),
            quantity: i.quantity,
          };
        }),
        feeAmount: toStripeAmount(fee, currency),
        destinationAccountId: venue.stripeAccountId!,
        expiresAt: order.expiresAt!,
        successUrl: `${base}/api/v1/checkout/return?order=${order.id}&result=success`,
        cancelUrl: `${base}/api/v1/checkout/return?order=${order.id}&result=cancel`,
      });
      await this.db
        .getRepository(Order)
        .update(order.id, { stripeCheckoutSessionId: session.id });
      return {
        order: presentOrder(await this.reload(order.id)),
        checkoutUrl: session.url,
      };
    } catch (err) {
      await this.release(order.id, 'cancelled');
      throw err;
    }
  }

  async getMine(id: string, user: AuthUser) {
    const order = await this.db.getRepository(Order).findOne({
      where: { id, userId: user.id },
      relations: { items: true },
    });
    if (!order) throw new NotFoundException('Order not found');
    return presentOrder(order);
  }

  /** Buyer abandons a pending order and frees the held tickets. */
  async cancelMine(id: string, user: AuthUser) {
    const order = await this.db
      .getRepository(Order)
      .findOne({ where: { id, userId: user.id } });
    if (!order) throw new NotFoundException('Order not found');
    if (order.status !== 'pending')
      throw new ConflictException(`Order is ${order.status}`);
    await this.release(id, 'cancelled');
    return this.getMine(id, user);
  }

  /** Stripe says the payment went through. Safe to call more than once. */
  async markPaid(
    orderId: string,
    paymentIntentId: string | null,
  ): Promise<void> {
    await this.db.transaction(async (tx) => {
      const order = await tx.findOne(Order, {
        where: { id: orderId },
        relations: { items: true },
        lock: { mode: 'pessimistic_write', tables: ['orders'] },
      });
      if (!order) {
        this.log.warn(`Payment for unknown order ${orderId}`);
        return;
      }
      if (order.status === 'paid' || order.status === 'refunded') return;
      if (order.status !== 'pending') {
        // The hold lapsed before Stripe confirmed. Re-take the tickets if
        // they are still there, otherwise refund the buyer in full.
        try {
          await this.reserve(tx, order.items);
        } catch {
          this.log.warn(
            `Order ${orderId} paid after its tickets were resold; refunding`,
          );
          if (paymentIntentId) await this.payments.refund(paymentIntentId);
          await tx.update(Order, orderId, {
            status: 'refunded',
            stripePaymentIntentId: paymentIntentId,
          });
          return;
        }
      }
      await this.confirm(tx, order, paymentIntentId);
    });
  }

  /** Checkout expired or failed: give the tickets back. */
  async markExpired(orderId: string): Promise<void> {
    await this.release(orderId, 'expired');
  }

  /** Releases holds whose checkout never completed (backstop to webhooks). */
  async sweepExpired(graceMinutes = 5): Promise<number> {
    const stale = await this.db
      .getRepository(Order)
      .createQueryBuilder('o')
      .select('o.id')
      .where(`o.status = 'pending'`)
      .andWhere(`o.expires_at < now() - make_interval(mins => :grace)`, {
        grace: graceMinutes,
      })
      .limit(500)
      .getMany();
    for (const o of stale) await this.release(o.id, 'expired');
    return stale.length;
  }

  /** Venue owner or admin refunds a paid order; tickets are voided. */
  async refund(orderId: string, user: AuthUser) {
    const order = await this.db
      .getRepository(Order)
      .findOne({ where: { id: orderId } });
    if (!order) throw new NotFoundException('Order not found');
    const event = await this.db
      .getRepository(Event)
      .findOneByOrFail({ id: order.eventId });
    if (!(await this.venues.canManage(event.venueId, user, ['owner']))) {
      throw new ForbiddenException();
    }
    if (order.status !== 'paid')
      throw new ConflictException(`Order is ${order.status}`);
    if (Number(order.total) > 0) {
      if (!order.stripePaymentIntentId)
        throw new ConflictException('No payment to refund');
      await this.payments.refund(order.stripePaymentIntentId);
    }
    await this.db.transaction(async (tx) => {
      await tx.update(Ticket, { orderId }, { status: 'void' });
      await this.returnInventory(tx, orderId);
      await tx.update(Order, orderId, { status: 'refunded' });
    });
    return presentOrder(await this.reload(orderId));
  }

  // ---- internals ----------------------------------------------------------

  private async loadSellable(dto: CreateOrderDto) {
    const repo = this.db.getRepository(Event);
    const event = await repo.findOne({
      where: { id: dto.eventId },
      relations: { venue: true },
    });
    if (
      !event ||
      event.status !== 'published' ||
      event.venue.status !== 'approved'
    ) {
      throw new NotFoundException('Event not found');
    }
    if (event.endsAt <= new Date())
      throw new ConflictException('This event has ended');
    const venue = await this.db
      .getRepository(Venue)
      .createQueryBuilder('v')
      .addSelect('v.stripeAccountId')
      .where('v.id = :id', { id: event.venueId })
      .getOneOrFail();

    const ids = dto.items.map((i) => i.tierId);
    if (new Set(ids).size !== ids.length) {
      throw new BadRequestException('List each ticket type once');
    }
    const tiers = await this.db
      .getRepository(TicketTier)
      .find({ where: { id: In(ids) } });
    if (
      tiers.length !== ids.length ||
      tiers.some((t) => t.eventId !== event.id)
    ) {
      throw new BadRequestException('Unknown ticket type for this event');
    }
    const now = new Date();
    for (const item of dto.items) {
      const t = tiers.find((x) => x.id === item.tierId)!;
      if (
        (t.salesStart && t.salesStart > now) ||
        (t.salesEnd && t.salesEnd <= now)
      ) {
        throw new ConflictException(`${t.name} is not on sale`);
      }
      if (item.quantity > t.maxPerOrder) {
        throw new BadRequestException(
          `At most ${t.maxPerOrder} × ${t.name} per order`,
        );
      }
    }
    return { event, venue, tiers };
  }

  private async assertOldEnough(userId: string, minAge: number) {
    const user = await this.db
      .getRepository(User)
      .findOneByOrFail({ id: userId });
    if (ageOn(user.dateOfBirth) < minAge) {
      throw new ForbiddenException(`This event is ${minAge}+`);
    }
  }

  /** Atomically takes stock; fails the whole order if any tier is short. */
  private async reserve(
    tx: EntityManager,
    items: { tierId: string; quantity: number }[],
  ) {
    for (const i of items) {
      const res = await tx
        .createQueryBuilder()
        .update(TicketTier)
        .set({ sold: () => 'sold + :qty' })
        .where('id = :id AND sold + :qty <= capacity', {
          id: i.tierId,
          qty: i.quantity,
        })
        .execute();
      if (!res.affected) throw new ConflictException('Not enough tickets left');
    }
  }

  private async returnInventory(tx: EntityManager, orderId: string) {
    await tx.query(
      `UPDATE ticket_tiers t SET sold = t.sold - i.quantity, updated_at = now()
       FROM order_items i WHERE i.order_id = $1 AND i.tier_id = t.id`,
      [orderId],
    );
  }

  private async release(orderId: string, status: 'expired' | 'cancelled') {
    await this.db.transaction(async (tx) => {
      const res = await tx
        .createQueryBuilder()
        .update(Order)
        .set({ status })
        .where(`id = :id AND status = 'pending'`, { id: orderId })
        .execute();
      if (res.affected) await this.returnInventory(tx, orderId);
    });
  }

  private async confirm(
    tx: EntityManager,
    order: Order,
    paymentIntentId: string | null,
  ) {
    const event = await tx.findOneByOrFail(Event, { id: order.eventId });
    const tickets = order.items.flatMap((i) =>
      Array.from({ length: i.quantity }, () =>
        tx.create(Ticket, {
          orderId: order.id,
          tierId: i.tierId,
          eventId: event.id,
          userId: order.userId,
          code: newTicketCode(),
        }),
      ),
    );
    await tx.save(tickets);
    await tx.update(Order, order.id, {
      status: 'paid',
      paidAt: new Date(),
      stripePaymentIntentId: paymentIntentId,
    });
  }

  private reload(id: string) {
    return this.db
      .getRepository(Order)
      .findOneOrFail({ where: { id }, relations: { items: true } });
  }
}
