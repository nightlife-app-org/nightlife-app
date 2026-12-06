// Seeds an admin, a venue owner and sample venues, events and ticket tiers
// in Asunción.
//   npm run build && npm run seed
import '../load-env.js';
import { DataSource } from 'typeorm';
import { hashPassword } from '../auth/password.js';
import { validateEnv } from '../config/env.js';
import { Event } from '../events/event.entity.js';
import { TicketTier } from '../ticketing/entities/ticket-tier.entity.js';
import { User } from '../users/user.entity.js';
import { VenueMember } from '../venues/entities/venue-member.entity.js';
import { VenueOpeningHours } from '../venues/entities/venue-opening-hours.entity.js';
import { Venue } from '../venues/entities/venue.entity.js';
import { buildTypeOrmOptions } from './typeorm.options.js';

const env = validateEnv(process.env);
if (env.NODE_ENV === 'production') {
  throw new Error('Refusing to seed a production database');
}
const db = await new DataSource(buildTypeOrmOptions(env)).initialize();

const password = await hashPassword('nightlife-dev-password');
const users = db.getRepository(User);
const upsertUser = async (
  email: string,
  displayName: string,
  role: 'user' | 'admin',
) =>
  (await users.findOneBy({ email })) ??
  users.save(
    users.create({
      email,
      displayName,
      role,
      passwordHash: password,
      dateOfBirth: '1995-01-01',
    }),
  );

await upsertUser('admin@nightlife.dev', 'Admin', 'admin');
const owner = await upsertUser('owner@nightlife.dev', 'Venue Owner', 'user');

const weekend = (opensAt: string, closesAt: string) =>
  [4, 5, 6].map((dayOfWeek) => ({ dayOfWeek, opensAt, closesAt }));

const venues = [
  {
    slug: 'club-lux',
    name: 'Club LUX',
    genres: ['house', 'techno'],
    description: 'Premier nightclub with world-class DJs and a VIP mezzanine.',
    address: 'Av. Mariscal López 1234',
    lat: -25.2637,
    lng: -57.5759,
    cover:
      'https://images.unsplash.com/photo-1566737236500-c8ac43014a67?w=1200',
    hours: weekend('23:00', '06:00'),
  },
  {
    slug: 'neon-nights',
    name: 'Neon Nights',
    genres: ['techno', 'electro'],
    description: 'Warehouse-style electronic club with an immersive light rig.',
    address: 'Av. España 567',
    lat: -25.2808,
    lng: -57.6394,
    cover:
      'https://images.unsplash.com/photo-1571266028243-d220c9c3b2d2?w=1200',
    hours: weekend('22:30', '05:30'),
  },
  {
    slug: 'rooftop-paradise',
    name: 'Rooftop Paradise',
    genres: ['reggaeton', 'pop'],
    description: 'Open-air rooftop with city views and sunset sessions.',
    address: 'Av. Aviadores del Chaco 890',
    lat: -25.2913,
    lng: -57.6083,
    cover:
      'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?w=1200',
    hours: weekend('20:00', '04:00'),
  },
];

for (const v of venues) {
  if (await db.getRepository(Venue).existsBy({ slug: v.slug })) continue;
  await db.transaction(async (tx) => {
    const venue = await tx.save(
      tx.create(Venue, {
        slug: v.slug,
        name: v.name,
        description: v.description,
        address: v.address,
        city: 'Asunción',
        countryCode: 'PY',
        timezone: 'America/Asuncion',
        location: { type: 'Point', coordinates: [v.lng, v.lat] },
        coverImageUrl: v.cover,
        genres: v.genres,
        minAge: 18,
        status: 'approved',
      }),
    );
    await tx.save(
      v.hours.map((h) =>
        tx.create(VenueOpeningHours, { ...h, venueId: venue.id }),
      ),
    );
    await tx.save(
      tx.create(VenueMember, {
        venueId: venue.id,
        userId: owner.id,
        role: 'owner',
      }),
    );
    for (let d = 0; d < 3; d++) {
      const startsAt = new Date();
      startsAt.setUTCDate(startsAt.getUTCDate() + d * 2);
      startsAt.setUTCHours(2, 0, 0, 0); // 23:00 in Asunción (UTC-3)
      const event = await tx.save(
        tx.create(Event, {
          venueId: venue.id,
          title: `${v.name} ${['Opening Night', 'Saturday Session', 'Late Edition'][d]}`,
          description: 'Sample event created by the seed script.',
          startsAt,
          endsAt: new Date(startsAt.getTime() + 6 * 3600_000),
          genres: v.genres,
          lineup: ['Resident DJ', 'Guest DJ'],
          priceFrom: '50000.00',
          currency: 'PYG',
          status: 'published',
        }),
      );
      // A free guest list works with no payment setup. Paid tiers need the
      // venue to finish Stripe payout onboarding first.
      await tx.save([
        tx.create(TicketTier, {
          eventId: event.id,
          name: 'Guest list',
          description: 'Free entry before 00:30.',
          price: '0.00',
          currency: 'PYG',
          capacity: 100,
          maxPerOrder: 2,
          sortOrder: 0,
        }),
        tx.create(TicketTier, {
          eventId: event.id,
          name: 'General admission',
          price: '50000.00',
          currency: 'PYG',
          capacity: 300,
          maxPerOrder: 6,
          sortOrder: 1,
        }),
        tx.create(TicketTier, {
          eventId: event.id,
          name: 'VIP',
          description: 'Fast-track entry and balcony access.',
          price: '150000.00',
          currency: 'PYG',
          capacity: 40,
          maxPerOrder: 4,
          sortOrder: 2,
        }),
      ]);
    }
  });
  console.log(`Seeded ${v.name}`);
}

await db.destroy();
console.log(
  'Seed complete. Dev logins: admin@nightlife.dev / owner@nightlife.dev, password nightlife-dev-password',
);
