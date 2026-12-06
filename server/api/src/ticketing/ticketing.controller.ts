import {
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { CurrentUser, Public, type AuthUser } from '../auth/decorators.js';
import {
  CheckInDto,
  CreateOrderDto,
  CreateTierDto,
  ManageEventsQueryDto,
  SyncCheckInsDto,
  UpdateTierDto,
} from './dto/ticketing.dto.js';
import { OrdersService } from './orders.service.js';
import { PayoutsService } from './payouts.service.js';
import { TicketsService } from './tickets.service.js';
import { TiersService } from './tiers.service.js';
import { VenueToolsService } from './venue-tools.service.js';

@ApiTags('ticketing')
@ApiBearerAuth()
@Controller({ version: '1' })
export class TicketingController {
  constructor(
    private readonly tiers: TiersService,
    private readonly orders: OrdersService,
    private readonly tickets: TicketsService,
    private readonly payouts: PayoutsService,
    private readonly tools: VenueToolsService,
  ) {}

  // Ticket types -------------------------------------------------------------

  @Public()
  @Get('events/:eventId/tiers')
  listTiers(
    @Param('eventId', ParseUUIDPipe) eventId: string,
    @CurrentUser() user?: AuthUser,
  ) {
    return this.tiers.listForEvent(eventId, user);
  }

  @Post('events/:eventId/tiers')
  createTier(
    @Param('eventId', ParseUUIDPipe) eventId: string,
    @Body() dto: CreateTierDto,
    @CurrentUser() user: AuthUser,
  ) {
    return this.tiers.create(eventId, dto, user);
  }

  @Patch('tiers/:id')
  updateTier(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateTierDto,
    @CurrentUser() user: AuthUser,
  ) {
    return this.tiers.update(id, dto, user);
  }

  // Orders (buyer) -----------------------------------------------------------

  /** Returns the order and, for paid orders, a Stripe Checkout URL to open. */
  @Post('orders')
  createOrder(@Body() dto: CreateOrderDto, @CurrentUser() user: AuthUser) {
    return this.orders.create(dto, user);
  }

  @Get('orders/:id')
  getOrder(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
  ) {
    return this.orders.getMine(id, user);
  }

  @Post('orders/:id/cancel')
  @HttpCode(200)
  cancelOrder(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
  ) {
    return this.orders.cancelMine(id, user);
  }

  @Get('me/tickets')
  myTickets(@CurrentUser() user: AuthUser) {
    return this.tickets.listMine(user);
  }

  // Venue staff ---------------------------------------------------------------

  @Post('orders/:id/refund')
  @HttpCode(200)
  refund(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
  ) {
    return this.orders.refund(id, user);
  }

  @Post('events/:eventId/check-ins')
  @HttpCode(200)
  checkIn(
    @Param('eventId', ParseUUIDPipe) eventId: string,
    @Body() dto: CheckInDto,
    @CurrentUser() user: AuthUser,
  ) {
    return this.tickets.checkIn(eventId, dto.code, user);
  }

  @Post('events/:eventId/check-ins/sync')
  @HttpCode(200)
  syncCheckIns(
    @Param('eventId', ParseUUIDPipe) eventId: string,
    @Body() dto: SyncCheckInsDto,
    @CurrentUser() user: AuthUser,
  ) {
    return this.tools.syncCheckIns(eventId, dto.codes, user);
  }

  @Get('events/:eventId/door-list')
  doorList(
    @Param('eventId', ParseUUIDPipe) eventId: string,
    @CurrentUser() user: AuthUser,
  ) {
    return this.tools.doorList(eventId, user);
  }

  @Get('venues/:id/manage/events')
  manageEvents(
    @Param('id', ParseUUIDPipe) id: string,
    @Query() q: ManageEventsQueryDto,
    @CurrentUser() user: AuthUser,
  ) {
    return this.tools.events(id, q.scope, user);
  }

  @Get('events/:eventId/door-stats')
  doorStats(
    @Param('eventId', ParseUUIDPipe) eventId: string,
    @CurrentUser() user: AuthUser,
  ) {
    return this.tickets.stats(eventId, user);
  }

  @Get('venues/:id/payouts')
  payoutStatus(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
  ) {
    return this.payouts.status(id, user);
  }

  @Post('venues/:id/payouts/onboarding')
  @HttpCode(200)
  payoutOnboarding(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
  ) {
    return this.payouts.onboardingLink(id, user);
  }
}
