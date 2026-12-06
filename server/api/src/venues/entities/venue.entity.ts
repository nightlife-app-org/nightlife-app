import {
  Column,
  CreateDateColumn,
  Entity,
  OneToMany,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
  type Point,
  type Relation,
} from 'typeorm';
import { VenueOpeningHours } from './venue-opening-hours.entity.js';

export const VENUE_STATUSES = ['pending', 'approved', 'suspended'] as const;
export type VenueStatus = (typeof VENUE_STATUSES)[number];

@Entity('venues')
export class Venue {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ type: 'varchar', length: 120, unique: true })
  slug: string;

  @Column({ type: 'varchar', length: 120 })
  name: string;

  @Column({ type: 'text', default: '' })
  description: string;

  @Column({ type: 'varchar', length: 255 })
  address: string;

  @Column({ type: 'varchar', length: 80 })
  city: string;

  @Column({ type: 'char', length: 2 })
  countryCode: string;

  /** IANA zone, e.g. America/Asuncion. Opening hours are local to it. */
  @Column({ type: 'varchar', length: 64 })
  timezone: string;

  @Column({ type: 'geography', spatialFeatureType: 'Point', srid: 4326 })
  location: Point;

  @Column({ type: 'varchar', length: 32, nullable: true })
  phone: string | null;

  @Column({ type: 'varchar', length: 500, nullable: true })
  websiteUrl: string | null;

  @Column({ type: 'varchar', length: 64, nullable: true })
  instagramHandle: string | null;

  @Column({ type: 'varchar', length: 500, nullable: true })
  coverImageUrl: string | null;

  @Column({ type: 'smallint', default: 18 })
  minAge: number;

  @Column({ type: 'varchar', length: 255, nullable: true })
  dressCode: string | null;

  @Column({ type: 'text', array: true, default: '{}' })
  genres: string[];

  @Column({
    type: 'enum',
    enum: VENUE_STATUSES,
    enumName: 'venue_status',
    default: 'pending',
  })
  status: VenueStatus;

  /** Stripe Connect account that receives ticket revenue. */
  @Column({ type: 'varchar', length: 64, nullable: true, select: false })
  stripeAccountId: string | null;

  /** True once Stripe says the account can accept payments. */
  @Column({ type: 'boolean', default: false })
  chargesEnabled: boolean;

  @OneToMany(() => VenueOpeningHours, (h) => h.venue, { cascade: true })
  openingHours: Relation<VenueOpeningHours>[];

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;

  @UpdateDateColumn({ type: 'timestamptz' })
  updatedAt: Date;
}
