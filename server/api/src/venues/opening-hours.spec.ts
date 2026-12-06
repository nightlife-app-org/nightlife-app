import { isOpenAt } from './opening-hours.js';

// Asunción is UTC-3 all year.
const tz = 'America/Asuncion';
const fridayNight = [{ dayOfWeek: 5, opensAt: '23:00', closesAt: '06:00' }];

describe('isOpenAt', () => {
  it('is open after opening on the same night', () => {
    // Fri 2026-12-04 23:30 local = Sat 02:30 UTC
    expect(isOpenAt(fridayNight, tz, new Date('2026-12-05T02:30:00Z'))).toBe(
      true,
    );
  });

  it('stays open past midnight into the next day', () => {
    // Sat 05:59 local
    expect(isOpenAt(fridayNight, tz, new Date('2026-12-05T08:59:00Z'))).toBe(
      true,
    );
  });

  it('is closed at the closing minute and before opening', () => {
    expect(isOpenAt(fridayNight, tz, new Date('2026-12-05T09:00:00Z'))).toBe(
      false,
    );
    expect(isOpenAt(fridayNight, tz, new Date('2026-12-05T01:59:00Z'))).toBe(
      false,
    );
  });

  it('handles same-day windows', () => {
    const lunch = [{ dayOfWeek: 1, opensAt: '12:00', closesAt: '15:00' }];
    // Mon 2026-12-07 13:00 local = 16:00 UTC
    expect(isOpenAt(lunch, tz, new Date('2026-12-07T16:00:00Z'))).toBe(true);
    expect(isOpenAt(lunch, tz, new Date('2026-12-07T18:00:00Z'))).toBe(false);
  });
});
