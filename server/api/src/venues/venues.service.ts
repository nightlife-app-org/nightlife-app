import { randomBytes } from 'node:crypto';
import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectDataSource, InjectRepository } from '@nestjs/typeorm';
import { DataSource, In, Repository, type SelectQueryBuilder } from 'typeorm';
import type { AuthUser } from '../auth/decorators.js';
import { decodeCursor, toPage, type Page } from '../common/pagination.js';
import type {
  CreateVenueDto,
  ListVenuesQueryDto,
  UpdateVenueDto,
} from './dto/venue.dto.js';
import {
  VenueMember,
  type VenueMemberRole,
} from './entities/venue-member.entity.js';
import { VenueOpeningHours } from './entities/venue-opening-hours.entity.js';
import { Venue, type VenueStatus } from './entities/venue.entity.js';
import { presentVenue, type VenueView } from './venue.presenter.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function slugify(name: string): string {
  return name
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 100);
}

@Injectable()
export class VenuesService {
  constructor(
    @InjectRepository(Venue) private readonly venues: Repository<Venue>,
    @InjectRepository(VenueMember)
    private readonly members: Repository<VenueMember>,
    @InjectRepository(VenueOpeningHours)
    private readonly hours: Repository<VenueOpeningHours>,
    @InjectDataSource() private readonly db: DataSource,
  ) {}

  async list(q: ListVenuesQueryDto): Promise<Page<VenueView>> {
    const qb = this.venues.createQueryBuilder('v').where('v.status = :status', {
      status: 'approved' satisfies VenueStatus,
    });
    this.applyFilters(qb, q);

    if (q.lat !== undefined && q.lng !== undefined) {
      const point = 'ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography';
      qb.andWhere(`ST_DWithin(v.location, ${point}, :radius)`)
        .addSelect(`ST_Distance(v.location, ${point})`, 'distance')
        .setParameters({ lat: q.lat, lng: q.lng, radius: q.radiusKm * 1000 })
        .orderBy('distance', 'ASC')
        .addOrderBy('v.id', 'ASC')
        .limit(q.limit);
      const { entities, raw } = await qb.getRawAndEntities();
      await this.attachHours(entities);
      const distances = new Map<string, number>(
        raw.map((r: { v_id: string; distance: string }) => [
          r.v_id,
          Number(r.distance),
        ]),
      );
      return {
        items: entities.map((v) =>
          presentVenue(v, { distanceMeters: distances.get(v.id) }),
        ),
        nextCursor: null,
      };
    }

    const cursor = decodeCursor(q.cursor);
    if (cursor) {
      qb.andWhere('(v.name, v.id) > (:cv, :cid)', {
        cv: cursor.v,
        cid: cursor.id,
      });
    }
    const rows = await qb
      .orderBy('v.name', 'ASC')
      .addOrderBy('v.id', 'ASC')
      .take(q.limit + 1)
      .getMany();
    const page = toPage(rows, q.limit, (v) => v.name);
    await this.attachHours(page.items);
    return {
      items: page.items.map((v) => presentVenue(v)),
      nextCursor: page.nextCursor,
    };
  }

  /** Venues the user owns or staffs, any status. */
  async listMine(
    userId: string,
  ): Promise<(VenueView & { myRole: VenueMemberRole })[]> {
    const members = await this.members.find({
      where: { userId },
    });
    if (!members.length) return [];
    const roles = new Map(members.map((m) => [m.venueId, m.role]));
    const rows = await this.venues.find({
      where: { id: In([...roles.keys()]) },
      order: { name: 'ASC' },
    });
    await this.attachHours(rows);
    return rows.map((v) => ({ ...presentVenue(v), myRole: roles.get(v.id)! }));
  }

  async get(idOrSlug: string, viewer?: AuthUser): Promise<VenueView> {
    const venue = await this.venues.findOne({
      where: UUID.test(idOrSlug) ? { id: idOrSlug } : { slug: idOrSlug },
      relations: { openingHours: true },
    });
    if (!venue) throw new NotFoundException('Venue not found');
    if (
      venue.status !== 'approved' &&
      !(await this.canManage(venue.id, viewer))
    ) {
      throw new NotFoundException('Venue not found');
    }
    return presentVenue(venue);
  }

  async create(dto: CreateVenueDto, user: AuthUser): Promise<VenueView> {
    const id = await this.db.transaction(async (tx) => {
      const { latitude, longitude, openingHours, ...rest } = dto;
      const venue = tx.create(Venue, {
        ...rest,
        countryCode: dto.countryCode.toUpperCase(),
        slug: `${slugify(dto.name) || 'venue'}-${randomBytes(3).toString('hex')}`,
        location: { type: 'Point', coordinates: [longitude, latitude] },
        status: 'pending',
      });
      const saved = await tx.save(venue);
      if (openingHours?.length) {
        await tx.save(
          openingHours.map((h) =>
            tx.create(VenueOpeningHours, { ...h, venueId: saved.id }),
          ),
        );
      }
      await tx.save(
        tx.create(VenueMember, {
          venueId: saved.id,
          userId: user.id,
          role: 'owner',
        }),
      );
      return saved.id;
    });
    return this.get(id, user);
  }

  async update(
    id: string,
    dto: UpdateVenueDto,
    user: AuthUser,
  ): Promise<VenueView> {
    await this.assertCanManage(id, user, ['owner']);
    await this.db.transaction(async (tx) => {
      const { latitude, longitude, openingHours, ...rest } = dto;
      const patch: Partial<Venue> = { ...rest };
      if (rest.countryCode) patch.countryCode = rest.countryCode.toUpperCase();
      if (latitude !== undefined || longitude !== undefined) {
        const current = await tx.findOneByOrFail(Venue, { id });
        const [lng0, lat0] = current.location.coordinates;
        patch.location = {
          type: 'Point',
          coordinates: [longitude ?? lng0, latitude ?? lat0],
        };
      }
      if (Object.keys(patch).length) await tx.update(Venue, id, patch);
      if (openingHours) {
        await tx.delete(VenueOpeningHours, { venueId: id });
        await tx.save(
          openingHours.map((h) =>
            tx.create(VenueOpeningHours, { ...h, venueId: id }),
          ),
        );
      }
    });
    return this.get(id, user);
  }

  async setStatus(id: string, status: VenueStatus): Promise<VenueView> {
    const res = await this.venues.update(id, { status });
    if (!res.affected) throw new NotFoundException('Venue not found');
    const venue = await this.venues.findOneOrFail({
      where: { id },
      relations: { openingHours: true },
    });
    return presentVenue(venue);
  }

  async canManage(
    venueId: string,
    user: AuthUser | undefined,
    roles: VenueMemberRole[] = ['owner', 'staff'],
  ): Promise<boolean> {
    if (!user) return false;
    if (user.role === 'admin') return true;
    return this.members.exists({
      where: { venueId, userId: user.id, role: In(roles) },
    });
  }

  async assertCanManage(
    venueId: string,
    user: AuthUser,
    roles: VenueMemberRole[] = ['owner', 'staff'],
  ): Promise<void> {
    if (!(await this.venues.exists({ where: { id: venueId } }))) {
      throw new NotFoundException('Venue not found');
    }
    if (!(await this.canManage(venueId, user, roles)))
      throw new ForbiddenException();
  }

  private applyFilters(qb: SelectQueryBuilder<Venue>, q: ListVenuesQueryDto) {
    if (q.city) qb.andWhere('lower(v.city) = lower(:city)', { city: q.city });
    if (q.q)
      qb.andWhere('v.name ILIKE :q', {
        q: `%${q.q.replace(/[%_\\]/g, '\\$&')}%`,
      });
    if (q.genres?.length)
      qb.andWhere('v.genres && :genres', { genres: q.genres });
  }

  private async attachHours(venues: Venue[]): Promise<void> {
    if (!venues.length) return;
    const all = await this.hours.find({
      where: { venueId: In(venues.map((v) => v.id)) },
    });
    for (const v of venues)
      v.openingHours = all.filter((h) => h.venueId === v.id);
  }
}
