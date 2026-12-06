import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryGeneratedColumn,
} from 'typeorm';

export const TICKET_STATUSES = ['valid', 'checked_in', 'void'] as const;
export type TicketStatus = (typeof TICKET_STATUSES)[number];

@Entity('tickets')
export class Ticket {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ type: 'uuid' })
  orderId: string;

  @Column({ type: 'uuid' })
  tierId: string;

  @Column({ type: 'uuid' })
  eventId: string;

  @Column({ type: 'uuid' })
  userId: string;

  /** Unguessable value encoded in the QR code and scanned at the door. */
  @Column({ type: 'varchar', length: 64 })
  code: string;

  @Column({
    type: 'enum',
    enum: TICKET_STATUSES,
    enumName: 'ticket_status',
    default: 'valid',
  })
  status: TicketStatus;

  @Column({ type: 'timestamptz', nullable: true })
  checkedInAt: Date | null;

  @Column({ type: 'uuid', nullable: true })
  checkedInBy: string | null;

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;
}
