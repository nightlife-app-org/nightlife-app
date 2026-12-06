import type { Venue } from './entities/venue.entity.js';
import { isOpenAt } from './opening-hours.js';

export type VenueView = ReturnType<typeof presentVenue>;

export function presentVenue(
  v: Venue,
  extra: { distanceMeters?: number } = {},
) {
  const [longitude, latitude] = v.location.coordinates;
  const openingHours = (v.openingHours ?? [])
    .map((h) => ({
      dayOfWeek: h.dayOfWeek,
      opensAt: h.opensAt.slice(0, 5),
      closesAt: h.closesAt.slice(0, 5),
    }))
    .sort(
      (a, b) => a.dayOfWeek - b.dayOfWeek || a.opensAt.localeCompare(b.opensAt),
    );
  return {
    id: v.id,
    slug: v.slug,
    name: v.name,
    description: v.description,
    address: v.address,
    city: v.city,
    countryCode: v.countryCode,
    timezone: v.timezone,
    latitude,
    longitude,
    phone: v.phone,
    websiteUrl: v.websiteUrl,
    instagramHandle: v.instagramHandle,
    coverImageUrl: v.coverImageUrl,
    minAge: v.minAge,
    dressCode: v.dressCode,
    genres: v.genres,
    status: v.status,
    openingHours,
    isOpenNow: v.openingHours ? isOpenAt(openingHours, v.timezone) : null,
    ...(extra.distanceMeters !== undefined
      ? { distanceMeters: Math.round(extra.distanceMeters) }
      : {}),
  };
}
