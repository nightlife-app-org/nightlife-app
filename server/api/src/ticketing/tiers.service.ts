import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import type { AuthUser } from '../auth/decorators.js';
import { Event } from '../events/event.entity.js';
import { fromHundredths, toHundredths } from '../payments/money.js';
import { VenuesService } from '../venues/venues.service.js';
import type { CreateTierDto, UpdateTierDto } from './dto/ticketing.dto.js';
import { TicketTier } from './entities/ticket-tier.entity.js';

export function presentTier(t: TicketTier, now = new Date()) {
  const available = Math.max(0, t.capacity - t.sold);
  const started = !t.salesStart || t.salesStart <= now;
  const ended = !!t.salesEnd && t.salesEnd <= now;
  return {
    id: t.id,
    eventId: t.eventId,
    name: t.name,
    description: t.description,
    price: Number(t.price),
    currency: t.currency,
    maxPerOrder: t.maxPerOrder,
    salesStart: t.salesStart?.toISOString() ?? null,
    salesEnd: t.salesEnd?.toISOString() ?? null,
    available,
    status: !started
      ? 'not_started'
      : ended
        ? 'ended'
        : available === 0
          ? 'sold_out'
          : 'on_sale',
  } as const;
}
export type TierView = ReturnType<typeof presentTier>;

@Injectable()
export class TiersService {
  constructor(
    @InjectRepository(TicketTier)
    private readonly tiers: Repository<TicketTier>,
    @InjectRepository(Event) private readonly events: Repository<Event>,
    private readonly venues: VenuesService,
  ) {}

  /** Tiers for an event the caller is allowed to see. */
  async listForEvent(
    eventId: string,
    viewer?: AuthUser,
  ): Promise<(TierView & { capacity?: number; sold?: number })[]> {
    const event = await this.events.findOne({
      where: { id: eventId },
      relations: { venue: true },
    });
    if (!event) throw new NotFoundException('Event not found');
    const isPublic =
      event.status !== 'draft' && event.venue.status === 'approved';
    const isManager = await this.venues.canManage(event.venueId, viewer);
    if (!isPublic && !isManager) throw new NotFoundException('Event not found');
    const rows = await this.tiers.find({
      where: { eventId },
      order: { sortOrder: 'ASC', createdAt: 'ASC' },
    });
    // Venue staff also see capacity and sales; the public sees availability.
    return rows.map((t) =>
      isManager
        ? { ...presentTier(t), capacity: t.capacity, sold: t.sold }
        : presentTier(t),
    );
  }

  async create(
    eventId: string,
    dto: CreateTierDto,
    user: AuthUser,
  ): Promise<TierView> {
    const event = await this.events.findOne({ where: { id: eventId } });
    if (!event) throw new NotFoundException('Event not found');
    await this.venues.assertCanManage(event.venueId, user);
    this.assertWindow(dto.salesStart, dto.salesEnd);
    const saved = await this.tiers.save(
      this.tiers.create({
        ...dto,
        eventId,
        currency: dto.currency.toUpperCase(),
        price: fromHundredths(toHundredths(dto.price)),
      }),
    );
    return presentTier(saved);
  }

  async update(
    id: string,
    dto: UpdateTierDto,
    user: AuthUser,
  ): Promise<TierView> {
    const tier = await this.tiers.findOne({ where: { id } });
    if (!tier) throw new NotFoundException('Ticket type not found');
    const event = await this.events.findOneByOrFail({ id: tier.eventId });
    await this.venues.assertCanManage(event.venueId, user);
    if (dto.capacity !== undefined && dto.capacity < tier.sold) {
      throw new BadRequestException(
        `Capacity can't go below the ${tier.sold} already sold`,
      );
    }
    if (
      tier.sold > 0 &&
      (dto.price !== undefined || dto.currency !== undefined)
    ) {
      throw new BadRequestException(
        "Price and currency can't change after sales start",
      );
    }
    this.assertWindow(
      dto.salesStart ?? tier.salesStart,
      dto.salesEnd ?? tier.salesEnd,
    );
    const { price, currency, ...rest } = dto;
    await this.tiers.update(id, {
      ...rest,
      ...(price !== undefined
        ? { price: fromHundredths(toHundredths(price)) }
        : {}),
      ...(currency !== undefined ? { currency: currency.toUpperCase() } : {}),
    });
    return presentTier(await this.tiers.findOneByOrFail({ id }));
  }

  private assertWindow(start?: Date | null, end?: Date | null) {
    if (start && end && end <= start) {
      throw new BadRequestException('salesEnd must be after salesStart');
    }
  }
}
