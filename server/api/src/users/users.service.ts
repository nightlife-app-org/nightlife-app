import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { User } from './user.entity.js';

@Injectable()
export class UsersService {
  constructor(
    @InjectRepository(User) private readonly repo: Repository<User>,
  ) {}

  create(
    data: Pick<User, 'email' | 'passwordHash' | 'displayName' | 'dateOfBirth'>,
  ) {
    return this.repo.save(this.repo.create(data));
  }

  findByEmail(email: string, opts: { withSecrets?: boolean } = {}) {
    const qb = this.repo
      .createQueryBuilder('u')
      .where('lower(u.email) = lower(:email)', { email });
    if (opts.withSecrets) qb.addSelect(['u.passwordHash', 'u.tokenVersion']);
    return qb.getOne();
  }

  findById(id: string, opts: { withSecrets?: boolean } = {}) {
    const qb = this.repo.createQueryBuilder('u').where('u.id = :id', { id });
    if (opts.withSecrets) qb.addSelect(['u.passwordHash', 'u.tokenVersion']);
    return qb.getOne();
  }

  async getById(id: string): Promise<User> {
    const user = await this.findById(id);
    if (!user) throw new NotFoundException('User not found');
    return user;
  }

  async bumpTokenVersion(id: string): Promise<void> {
    await this.repo.increment({ id }, 'tokenVersion', 1);
  }

  /**
   * Account deletion (required by both app stores). Soft-deletes and scrubs
   * personal data so the email can be reused.
   */
  async deleteAccount(id: string): Promise<void> {
    await this.repo.update(id, {
      email: `deleted+${id}@invalid.local`,
      displayName: 'Deleted user',
      passwordHash: '!',
    });
    await this.repo.increment({ id }, 'tokenVersion', 1);
    await this.repo.softDelete(id);
  }
}
