import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import {
  CurrentUser,
  Public,
  Roles,
  type AuthUser,
} from '../auth/decorators.js';
import {
  CreateVenueDto,
  ListVenuesQueryDto,
  UpdateVenueDto,
  UpdateVenueStatusDto,
} from './dto/venue.dto.js';
import { VenuesService } from './venues.service.js';

@ApiTags('venues')
@Controller({ path: 'venues', version: '1' })
export class VenuesController {
  constructor(private readonly venues: VenuesService) {}

  @Public()
  @Get()
  list(@Query() q: ListVenuesQueryDto) {
    return this.venues.list(q);
  }

  @ApiBearerAuth()
  @Get('mine')
  mine(@CurrentUser() user: AuthUser) {
    return this.venues.listMine(user.id);
  }

  @Public()
  @Get(':idOrSlug')
  get(@Param('idOrSlug') idOrSlug: string, @CurrentUser() user?: AuthUser) {
    return this.venues.get(idOrSlug, user);
  }

  /** Any signed-in user can apply to list a venue; it starts as pending. */
  @ApiBearerAuth()
  @Post()
  create(@Body() dto: CreateVenueDto, @CurrentUser() user: AuthUser) {
    return this.venues.create(dto, user);
  }

  @ApiBearerAuth()
  @Patch(':id')
  update(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateVenueDto,
    @CurrentUser() user: AuthUser,
  ) {
    return this.venues.update(id, dto, user);
  }

  @ApiBearerAuth()
  @Roles('admin')
  @Patch(':id/status')
  setStatus(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateVenueStatusDto,
  ) {
    return this.venues.setStatus(id, dto.status);
  }
}
