import {
  Column,
  Entity,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
  type Relation,
} from 'typeorm';
import { Venue } from './venue.entity.js';

/**
 * One opening window. closesAt <= opensAt means it closes the next day
 * (e.g. 23:00 -> 06:00), which is the normal case for clubs.
 */
@Entity('venue_opening_hours')
export class VenueOpeningHours {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ type: 'uuid' })
  venueId: string;

  @ManyToOne(() => Venue, (v) => v.openingHours, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'venue_id' })
  venue: Relation<Venue>;

  /** 0 = Sunday ... 6 = Saturday */
  @Column({ type: 'smallint' })
  dayOfWeek: number;

  @Column({ type: 'time' })
  opensAt: string;

  @Column({ type: 'time' })
  closesAt: string;
}
