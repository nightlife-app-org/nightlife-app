import { ConflictException, Inject, Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import type { AuthUser } from '../auth/decorators.js';
import type { Env } from '../config/env.js';
import {
  PAYMENTS_GATEWAY,
  type PaymentsGateway,
} from '../payments/payments.gateway.js';
import { Venue } from '../venues/entities/venue.entity.js';
import { VenuesService } from '../venues/venues.service.js';

/** Venue payouts through Stripe Connect Express. */
@Injectable()
export class PayoutsService {
  constructor(
    @InjectRepository(Venue) private readonly venueRepo: Repository<Venue>,
    @Inject(PAYMENTS_GATEWAY) private readonly payments: PaymentsGateway,
    private readonly venues: VenuesService,
    private readonly config: ConfigService<Env, true>,
  ) {}

  async status(venueId: string, user: AuthUser) {
    await this.venues.assertCanManage(venueId, user, ['owner']);
    const v = await this.load(venueId);
    return {
      paymentsAvailable: this.payments.enabled,
      connected: !!v.stripeAccountId,
      chargesEnabled: v.chargesEnabled,
    };
  }

  /** Returns a Stripe-hosted onboarding URL for the venue owner. */
  async onboardingLink(venueId: string, user: AuthUser) {
    await this.venues.assertCanManage(venueId, user, ['owner']);
    const v = await this.load(venueId);
    if (v.status !== 'approved') {
      throw new ConflictException(
        'The venue must be approved before setting up payouts',
      );
    }
    let accountId = v.stripeAccountId;
    if (!accountId) {
      accountId = await this.payments.createConnectedAccount({
        country: v.countryCode,
        venueId: v.id,
      });
      await this.venueRepo.update(v.id, { stripeAccountId: accountId });
    }
    const base = this.config.get('PUBLIC_API_URL', { infer: true });
    const url = await this.payments.createOnboardingLink({
      accountId,
      refreshUrl: `${base}/api/v1/payouts/return?venue=${v.id}&result=refresh`,
      returnUrl: `${base}/api/v1/payouts/return?venue=${v.id}&result=done`,
    });
    return { url };
  }

  async setChargesEnabled(accountId: string, chargesEnabled: boolean) {
    await this.venueRepo
      .createQueryBuilder()
      .update(Venue)
      .set({ chargesEnabled })
      .where('stripe_account_id = :accountId', { accountId })
      .execute();
  }

  private load(id: string) {
    return this.venueRepo
      .createQueryBuilder('v')
      .addSelect('v.stripeAccountId')
      .where('v.id = :id', { id })
      .getOneOrFail();
  }
}
