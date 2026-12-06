import {
  Column,
  CreateDateColumn,
  Entity,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
  type Relation,
} from 'typeorm';
import { Venue } from '../venues/entities/venue.entity.js';

export const EVENT_STATUSES = ['draft', 'published', 'cancelled'] as const;
export type EventStatus = (typeof EVENT_STATUSES)[number];

@Entity('events')
export class Event {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ type: 'uuid' })
  venueId: string;

  @ManyToOne(() => Venue, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'venue_id' })
  venue: Relation<Venue>;

  @Column({ type: 'varchar', length: 140 })
  title: string;

  @Column({ type: 'text', default: '' })
  description: string;

  @Column({ type: 'timestamptz' })
  startsAt: Date;

  @Column({ type: 'timestamptz' })
  endsAt: Date;

  @Column({ type: 'varchar', length: 500, nullable: true })
  coverImageUrl: string | null;

  @Column({ type: 'text', array: true, default: '{}' })
  genres: string[];

  @Column({ type: 'text', array: true, default: '{}' })
  lineup: string[];

  @Column({ type: 'smallint', nullable: true })
  minAge: number | null;

  @Column({ type: 'numeric', precision: 10, scale: 2, nullable: true })
  priceFrom: string | null;

  @Column({ type: 'char', length: 3, nullable: true })
  currency: string | null;

  @Column({
    type: 'enum',
    enum: EVENT_STATUSES,
    enumName: 'event_status',
    default: 'draft',
  })
  status: EventStatus;

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;

  @UpdateDateColumn({ type: 'timestamptz' })
  updatedAt: Date;
}
