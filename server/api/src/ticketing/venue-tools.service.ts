import { createHash } from 'node:crypto';
import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';
import type { AuthUser } from '../auth/decorators.js';
import { Event } from '../events/event.entity.js';
import { presentEvent } from '../events/events.service.js';
import { VenuesService } from '../venues/venues.service.js';
import { TicketsService } from './tickets.service.js';

/** SHA-256 of a ticket code, hex. What scanner devices store offline. */
export const hashTicketCode = (code: string) =>
  createHash('sha256').update(code).digest('hex');

/** Read models for venue staff: event sales, and the door list. */
@Injectable()
export class VenueToolsService {
  constructor(
    @InjectDataSource() private readonly db: DataSource,
    private readonly venues: VenuesService,
    private readonly tickets: TicketsService,
  ) {}

  /**
   * Every event of a venue (drafts included) with ticket and revenue totals.
   * `upcoming` keeps events that ended less than 12 hours ago, so tonight's
   * party stays on the list until the morning.
   */
  async events(venueId: string, scope: 'upcoming' | 'past', user: AuthUser) {
    await this.venues.assertCanManage(venueId, user);
    const cutoff = new Date(Date.now() - 12 * 3600_000);
    const qb = this.db
      .getRepository(Event)
      .createQueryBuilder('e')
      .innerJoinAndSelect('e.venue', 'v')
      .where('e.venue_id = :venueId', { venueId });
    if (scope === 'upcoming') {
      qb.andWhere('e.ends_at > :cutoff', { cutoff }).orderBy(
        'e.starts_at',
        'ASC',
      );
    } else {
      qb.andWhere('e.ends_at <= :cutoff', { cutoff }).orderBy(
        'e.starts_at',
        'DESC',
      );
    }
    const events = await qb.take(50).getMany();
    if (!events.length) return [];

    const ids = events.map((e) => e.id);
    const ticketRows: {
      eventId: string;
      issued: number;
      checkedIn: number;
    }[] = await this.db.query(
      `SELECT event_id AS "eventId",
              count(*) FILTER (WHERE status <> 'void')::int AS issued,
              count(*) FILTER (WHERE status = 'checked_in')::int AS "checkedIn"
       FROM tickets WHERE event_id = ANY($1) GROUP BY event_id`,
      [ids],
    );
    const salesRows: {
      eventId: string;
      currency: string;
      gross: string;
      orders: number;
    }[] = await this.db.query(
      `SELECT event_id AS "eventId", currency,
              sum(subtotal)::text AS gross, count(*)::int AS orders
       FROM orders WHERE event_id = ANY($1) AND status = 'paid'
       GROUP BY event_id, currency`,
      [ids],
    );
    const capacityRows: { eventId: string; capacity: number }[] =
      await this.db.query(
        `SELECT event_id AS "eventId", sum(capacity)::int AS capacity
         FROM ticket_tiers WHERE event_id = ANY($1) GROUP BY event_id`,
        [ids],
      );
    const tickets = new Map(ticketRows.map((r) => [r.eventId, r]));
    const capacity = new Map(capacityRows.map((r) => [r.eventId, r.capacity]));
    return events.map((e) => {
      const t = tickets.get(e.id);
      return {
        ...presentEvent(e),
        stats: {
          capacity: capacity.get(e.id) ?? 0,
          issued: t?.issued ?? 0,
          checkedIn: t?.checkedIn ?? 0,
          // Ticket revenue before the platform fee, per currency. `orders`
          // counts confirmed orders, free ones included.
          sales: salesRows
            .filter((r) => r.eventId === e.id)
            .map((r) => ({
              currency: r.currency,
              gross: Number(r.gross),
              orders: r.orders,
            })),
        },
      };
    });
  }

  /**
   * Everything a scanner needs to keep working without signal. Codes are
   * sent hashed: a lost door phone can check tickets but can't mint them.
   */
  async doorList(eventId: string, user: AuthUser) {
    const event = await this.db
      .getRepository(Event)
      .findOne({ where: { id: eventId } });
    if (!event) throw new NotFoundException('Event not found');
    await this.venues.assertCanManage(event.venueId, user);
    const rows: {
      code: string;
      status: string;
      tierName: string;
      checkedInAt: Date | null;
    }[] = await this.db.query(
      `SELECT t.code, t.status, tt.name AS "tierName",
              t.checked_in_at AS "checkedInAt"
       FROM tickets t JOIN ticket_tiers tt ON tt.id = t.tier_id
       WHERE t.event_id = $1`,
      [eventId],
    );
    return {
      eventId,
      generatedAt: new Date().toISOString(),
      tickets: rows.map((r) => ({
        codeHash: hashTicketCode(r.code),
        status: r.status,
        tierName: r.tierName,
        checkedInAt: r.checkedInAt?.toISOString() ?? null,
      })),
    };
  }

  /**
   * Uploads scans made offline. Each code goes through the same single-use
   * check-in as a live scan, so two offline phones that let the same ticket
   * in are reported as `already_checked_in` for the later upload.
   */
  async syncCheckIns(eventId: string, codes: string[], user: AuthUser) {
    const results = [];
    for (const code of codes) {
      results.push({
        code,
        ...(await this.tickets.checkIn(eventId, code, user)),
      });
    }
    return { results };
  }
}
