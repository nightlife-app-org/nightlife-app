import type { DataSourceOptions } from 'typeorm';
import { SnakeNamingStrategy } from './snake-naming.strategy.js';
import { User } from '../users/user.entity.js';
import { Venue } from '../venues/entities/venue.entity.js';
import { VenueMember } from '../venues/entities/venue-member.entity.js';
import { VenueOpeningHours } from '../venues/entities/venue-opening-hours.entity.js';
import { Event } from '../events/event.entity.js';
import { Init1765015200000 } from './migrations/1765015200000-Init.js';
import { Ticketing1765036800000 } from './migrations/1765036800000-Ticketing.js';
import { OrderItem } from '../ticketing/entities/order-item.entity.js';
import { Order } from '../ticketing/entities/order.entity.js';
import { TicketTier } from '../ticketing/entities/ticket-tier.entity.js';
import { Ticket } from '../ticketing/entities/ticket.entity.js';

export const entities = [
  User,
  Venue,
  VenueMember,
  VenueOpeningHours,
  Event,
  TicketTier,
  Order,
  OrderItem,
  Ticket,
];
export const migrations = [Init1765015200000, Ticketing1765036800000];

export function buildTypeOrmOptions(env: {
  DATABASE_URL: string;
  DATABASE_SSL: boolean;
}): DataSourceOptions {
  return {
    type: 'postgres',
    url: env.DATABASE_URL,
    ssl: env.DATABASE_SSL ? { rejectUnauthorized: false } : false,
    entities,
    migrations,
    namingStrategy: new SnakeNamingStrategy(),
    synchronize: false,
    migrationsTableName: 'migrations',
  };
}
