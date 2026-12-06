import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectDataSource } from '@nestjs/typeorm';
import { DataSource } from 'typeorm';
import type { AuthUser } from '../auth/decorators.js';
import { Event } from '../events/event.entity.js';
import { VenuesService } from '../venues/venues.service.js';
import { TicketTier } from './entities/ticket-tier.entity.js';
import { Ticket } from './entities/ticket.entity.js';

export type CheckInResult =
  'admitted' | 'already_checked_in' | 'void' | 'not_found' | 'wrong_event';

@Injectable()
export class TicketsService {
  constructor(
    @InjectDataSource() private readonly db: DataSource,
    private readonly venues: VenuesService,
  ) {}

  /** The signed-in user's tickets, upcoming events first. */
  async listMine(user: AuthUser) {
    const rows = await this.db
      .getRepository(Ticket)
      .createQueryBuilder('t')
      .innerJoin(Event, 'e', 'e.id = t.event_id')
      .innerJoin('e.venue', 'v')
      .innerJoin(TicketTier, 'tt', 'tt.id = t.tier_id')
      .select([
        't.id AS id',
        't.code AS code',
        't.status AS status',
        't.checked_in_at AS "checkedInAt"',
        'tt.name AS "tierName"',
        'e.id AS "eventId"',
        'e.title AS "eventTitle"',
        'e.starts_at AS "startsAt"',
        'e.ends_at AS "endsAt"',
        'e.cover_image_url AS "coverImageUrl"',
        'v.name AS "venueName"',
        'v.address AS "venueAddress"',
      ])
      .where('t.user_id = :uid', { uid: user.id })
      .andWhere(`t.status <> 'void'`)
      .orderBy('e.ends_at < now()', 'ASC')
      .addOrderBy('e.starts_at', 'ASC')
      .getRawMany<Record<string, unknown>>();
    return rows.map((r) => ({
      ...r,
      startsAt: (r.startsAt as Date).toISOString(),
      endsAt: (r.endsAt as Date).toISOString(),
      checkedInAt: r.checkedInAt ? (r.checkedInAt as Date).toISOString() : null,
    }));
  }

  /**
   * Door check-in. Admits a valid ticket exactly once, even if two scanners
   * read it at the same moment (single conditional UPDATE).
   */
  async checkIn(eventId: string, code: string, staff: AuthUser) {
    const event = await this.db
      .getRepository(Event)
      .findOne({ where: { id: eventId } });
    if (!event) throw new NotFoundException('Event not found');
    await this.venues.assertCanManage(event.venueId, staff);

    const res = await this.db
      .createQueryBuilder()
      .update(Ticket)
      .set({
        status: 'checked_in',
        checkedInAt: () => 'now()',
        checkedInBy: staff.id,
      })
      .where(`code = :code AND event_id = :eventId AND status = 'valid'`, {
        code,
        eventId,
      })
      .returning(['id', 'tierId'])
      .execute();

    const ticket = await this.db
      .getRepository(Ticket)
      .findOne({ where: { code } });
    let result: CheckInResult;
    if (res.affected) result = 'admitted';
    else if (!ticket) result = 'not_found';
    else if (ticket.eventId !== eventId) result = 'wrong_event';
    else if (ticket.status === 'void') result = 'void';
    else result = 'already_checked_in';

    const tier =
      ticket && ticket.eventId === eventId
        ? await this.db
            .getRepository(TicketTier)
            .findOneBy({ id: ticket.tierId })
        : null;
    return {
      result,
      ticketId: ticket && ticket.eventId === eventId ? ticket.id : null,
      tierName: tier?.name ?? null,
      checkedInAt: ticket?.checkedInAt?.toISOString() ?? null,
    };
  }

  /** Door counts for the venue dashboard. */
  async stats(eventId: string, staff: AuthUser) {
    const event = await this.db
      .getRepository(Event)
      .findOne({ where: { id: eventId } });
    if (!event) throw new NotFoundException('Event not found');
    await this.venues.assertCanManage(event.venueId, staff);
    const [row] = await this.db.query(
      `SELECT count(*) FILTER (WHERE status <> 'void')::int AS issued,
              count(*) FILTER (WHERE status = 'checked_in')::int AS "checkedIn"
       FROM tickets WHERE event_id = $1`,
      [eventId],
    );
    return row as { issued: number; checkedIn: number };
  }
}
