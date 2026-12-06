import { ApiProperty, ApiPropertyOptional, PartialType } from '@nestjs/swagger';
import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsIn,
  IsInt,
  IsISO31661Alpha2,
  IsLatitude,
  IsLongitude,
  IsNumber,
  IsOptional,
  IsString,
  IsTimeZone,
  IsUrl,
  Length,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { CursorQueryDto } from '../../common/pagination.js';
import { VENUE_STATUSES, type VenueStatus } from '../entities/venue.entity.js';

const HHMM = /^([01]\d|2[0-3]):[0-5]\d$/;
const toList = ({ value }: { value: unknown }) =>
  typeof value === 'string'
    ? value
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean)
    : value;

export class OpeningHoursDto {
  @ApiProperty({ minimum: 0, maximum: 6, description: '0 = Sunday' })
  @IsInt()
  @Min(0)
  @Max(6)
  dayOfWeek: number;

  @ApiProperty({ example: '23:00' })
  @Matches(HHMM)
  opensAt: string;

  @ApiProperty({
    example: '06:00',
    description: 'Earlier than opensAt = next day',
  })
  @Matches(HHMM)
  closesAt: string;
}

export class CreateVenueDto {
  @ApiProperty() @IsString() @Length(2, 120) name: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(5000)
  description?: string;
  @ApiProperty() @IsString() @Length(3, 255) address: string;
  @ApiProperty({ example: 'Asunción' }) @IsString() @Length(2, 80) city: string;
  @ApiProperty({ example: 'PY' }) @IsISO31661Alpha2() countryCode: string;
  @ApiProperty({ example: 'America/Asuncion' }) @IsTimeZone() timezone: string;
  @ApiProperty() @IsLatitude() latitude: number;
  @ApiProperty() @IsLongitude() longitude: number;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(32)
  phone?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsUrl({ require_protocol: true })
  websiteUrl?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @Matches(/^[A-Za-z0-9._]{1,30}$/)
  instagramHandle?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsUrl({ require_protocol: true })
  coverImageUrl?: string;
  @ApiPropertyOptional({ default: 18 })
  @IsOptional()
  @IsInt()
  @Min(0)
  @Max(25)
  minAge?: number;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(255)
  dressCode?: string;

  @ApiPropertyOptional({ type: [String] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(10)
  @IsString({ each: true })
  @MaxLength(40, { each: true })
  genres?: string[];

  @ApiPropertyOptional({ type: [OpeningHoursDto] })
  @IsOptional()
  @IsArray()
  @ArrayMaxSize(21)
  @ValidateNested({ each: true })
  @Type(() => OpeningHoursDto)
  openingHours?: OpeningHoursDto[];
}

export class UpdateVenueDto extends PartialType(CreateVenueDto) {}

export class UpdateVenueStatusDto {
  @ApiProperty({ enum: VENUE_STATUSES })
  @IsIn(VENUE_STATUSES)
  status: VenueStatus;
}

export class ListVenuesQueryDto extends CursorQueryDto {
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(80) city?: string;

  @ApiPropertyOptional({ description: 'Name contains (case-insensitive)' })
  @IsOptional()
  @IsString()
  @MaxLength(80)
  q?: string;

  @ApiPropertyOptional({ description: 'Comma-separated genres (any match)' })
  @IsOptional()
  @Transform(toList)
  @IsString({ each: true })
  genres?: string[];

  @ApiPropertyOptional({
    description: 'With lng: sort by distance, disables cursor',
  })
  @IsOptional()
  @Type(() => Number)
  @IsLatitude()
  lat?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @Type(() => Number)
  @IsLongitude()
  lng?: number;

  @ApiPropertyOptional({ default: 10, maximum: 100 })
  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0.1)
  @Max(100)
  radiusKm: number = 10;
}
