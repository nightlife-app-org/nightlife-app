import { Column, CreateDateColumn, Entity, PrimaryColumn } from 'typeorm';

export const VENUE_MEMBER_ROLES = ['owner', 'staff'] as const;
export type VenueMemberRole = (typeof VENUE_MEMBER_ROLES)[number];

@Entity('venue_members')
export class VenueMember {
  @PrimaryColumn({ type: 'uuid' })
  venueId: string;

  @PrimaryColumn({ type: 'uuid' })
  userId: string;

  @Column({
    type: 'enum',
    enum: VENUE_MEMBER_ROLES,
    enumName: 'venue_member_role',
  })
  role: VenueMemberRole;

  @CreateDateColumn({ type: 'timestamptz' })
  createdAt: Date;
}
