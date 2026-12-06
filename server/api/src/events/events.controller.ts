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
import { CurrentUser, Public, type AuthUser } from '../auth/decorators.js';
import {
  CreateEventDto,
  ListEventsQueryDto,
  UpdateEventDto,
} from './dto/event.dto.js';
import { EventsService } from './events.service.js';

@ApiTags('events')
@Controller({ version: '1' })
export class EventsController {
  constructor(private readonly events: EventsService) {}

  @Public()
  @Get('events')
  list(@Query() q: ListEventsQueryDto) {
    return this.events.list(q);
  }

  @Public()
  @Get('events/:id')
  get(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user?: AuthUser) {
    return this.events.get(id, user);
  }

  @ApiBearerAuth()
  @Post('venues/:venueId/events')
  create(
    @Param('venueId', ParseUUIDPipe) venueId: string,
    @Body() dto: CreateEventDto,
    @CurrentUser() user: AuthUser,
  ) {
    return this.events.create(venueId, dto, user);
  }

  @ApiBearerAuth()
  @Patch('events/:id')
  update(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateEventDto,
    @CurrentUser() user: AuthUser,
  ) {
    return this.events.update(id, dto, user);
  }
}
