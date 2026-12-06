import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
} from 'typeorm';

@Entity('ticket_tiers')
export class TicketTier {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ type: 'uuid' })
  eventId: string;

  @Column({ type: 'varchar', length: 80 })
  name: string;

  @Column({ type: 'varchar', length: 500, default: '' })
  description: string;

  /** Major units as a decimal string, e.g. "50000.00". */
  @Column({ type: 'numeric', precision: 12, scale: 2 })
  price: string;

  @Column({ type: 'char', length: 3 })
  currency: string;

  @Column({ type: 'int' })
  capacity: number;

  /** Sold plus held by pending orders. Never above capacity (DB check). */
  @Column({ type: 'int', default: 0 })
  sold: number;

  @Column({ type: 'smallint', default: 10 })
  maxPerOrder: number;

  @Column({ type: 'timestamptz', nullable: true })
  salesStart: Date | null;

  @Column({ type: 'timestamptz', nullable: true })
  salesEnd: Date | null;

  @Column({ type: 'smallint', default: 0 })
  sortOrder: number;

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;

  @UpdateDateColumn({ type: 'timestamptz' })
  updatedAt: Date;
}
