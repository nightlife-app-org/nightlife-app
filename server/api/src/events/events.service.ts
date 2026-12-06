import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import type { AuthUser } from '../auth/decorators.js';
import { decodeCursor, toPage, type Page } from '../common/pagination.js';
import { VenuesService } from '../venues/venues.service.js';
import type {
  CreateEventDto,
  ListEventsQueryDto,
  UpdateEventDto,
} from './dto/event.dto.js';
import { Event } from './event.entity.js';

export function presentEvent(e: Event) {
  const [longitude, latitude] = e.venue?.location?.coordinates ?? [];
  return {
    id: e.id,
    title: e.title,
    description: e.description,
    startsAt: e.startsAt.toISOString(),
    endsAt: e.endsAt.toISOString(),
    coverImageUrl: e.coverImageUrl ?? e.venue?.coverImageUrl ?? null,
    genres: e.genres,
    lineup: e.lineup,
    minAge: e.minAge ?? e.venue?.minAge ?? null,
    priceFrom: e.priceFrom === null ? null : Number(e.priceFrom),
    currency: e.currency,
    status: e.status,
    venue: e.venue
      ? {
          id: e.venue.id,
          slug: e.venue.slug,
          name: e.venue.name,
          city: e.venue.city,
          address: e.venue.address,
          latitude,
          longitude,
        }
      : null,
  };
}
export type EventView = ReturnType<typeof presentEvent>;

@Injectable()
export class EventsService {
  constructor(
    @InjectRepository(Event) private readonly events: Repository<Event>,
    private readonly venues: VenuesService,
  ) {}

  async list(q: ListEventsQueryDto): Promise<Page<EventView>> {
    const from = q.from ?? new Date();
    const qb = this.events
      .createQueryBuilder('e')
      .innerJoinAndSelect('e.venue', 'v')
      .where(`e.status = 'published'`)
      .andWhere(`v.status = 'approved'`)
      .andWhere('e.ends_at > :from', { from });
    if (q.to) qb.andWhere('e.starts_at < :to', { to: q.to });
    if (q.city) qb.andWhere('lower(v.city) = lower(:city)', { city: q.city });
    if (q.venueId) qb.andWhere('e.venue_id = :venueId', { venueId: q.venueId });
    if (q.genres?.length)
      qb.andWhere('e.genres && :genres', { genres: q.genres });
    if (q.lat !== undefined && q.lng !== undefined) {
      qb.andWhere(
        'ST_DWithin(v.location, ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography, :radius)',
        { lat: q.lat, lng: q.lng, radius: q.radiusKm * 1000 },
      );
    }
    const cursor = decodeCursor(q.cursor);
    if (cursor) {
      qb.andWhere('(e.starts_at, e.id) > (:cv, :cid)', {
        cv: new Date(cursor.v),
        cid: cursor.id,
      });
    }
    const rows = await qb
      .orderBy('e.starts_at', 'ASC')
      .addOrderBy('e.id', 'ASC')
      .take(q.limit + 1)
      .getMany();
    const page = toPage(rows, q.limit, (e) => e.startsAt.toISOString());
    return { items: page.items.map(presentEvent), nextCursor: page.nextCursor };
  }

  async get(id: string, viewer?: AuthUser): Promise<EventView> {
    const e = await this.events.findOne({
      where: { id },
      relations: { venue: true },
    });
    if (!e) throw new NotFoundException('Event not found');
    const isPublic = e.status !== 'draft' && e.venue.status === 'approved';
    if (!isPublic && !(await this.venues.canManage(e.venueId, viewer))) {
      throw new NotFoundException('Event not found');
    }
    return presentEvent(e);
  }

  async create(
    venueId: string,
    dto: CreateEventDto,
    user: AuthUser,
  ): Promise<EventView> {
    await this.venues.assertCanManage(venueId, user);
    this.assertTimes(dto.startsAt, dto.endsAt);
    const saved = await this.events.save(
      this.events.create({
        ...dto,
        venueId,
        currency: dto.currency?.toUpperCase(),
        priceFrom: dto.priceFrom?.toFixed(2),
      }),
    );
    return this.get(saved.id, user);
  }

  async update(
    id: string,
    dto: UpdateEventDto,
    user: AuthUser,
  ): Promise<EventView> {
    const e = await this.events.findOne({ where: { id } });
    if (!e) throw new NotFoundException('Event not found');
    await this.venues.assertCanManage(e.venueId, user);
    this.assertTimes(dto.startsAt ?? e.startsAt, dto.endsAt ?? e.endsAt);
    const { priceFrom, currency, ...rest } = dto;
    await this.events.update(id, {
      ...rest,
      ...(priceFrom !== undefined ? { priceFrom: priceFrom.toFixed(2) } : {}),
      ...(currency !== undefined ? { currency: currency.toUpperCase() } : {}),
    });
    return this.get(id, user);
  }

  private assertTimes(startsAt: Date, endsAt: Date) {
    if (endsAt <= startsAt)
      throw new BadRequestException('endsAt must be after startsAt');
    if (endsAt.getTime() - startsAt.getTime() > 1000 * 60 * 60 * 72) {
      throw new BadRequestException('Events can last at most 72 hours');
    }
  }
}
