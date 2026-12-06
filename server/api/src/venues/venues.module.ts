import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { VenueMember } from './entities/venue-member.entity.js';
import { VenueOpeningHours } from './entities/venue-opening-hours.entity.js';
import { Venue } from './entities/venue.entity.js';
import { VenuesController } from './venues.controller.js';
import { VenuesService } from './venues.service.js';

@Module({
  imports: [TypeOrmModule.forFeature([Venue, VenueMember, VenueOpeningHours])],
  controllers: [VenuesController],
  providers: [VenuesService],
  exports: [VenuesService],
})
export class VenuesModule {}
