import { BadRequestException } from '@nestjs/common';
import { decodeCursor, encodeCursor, toPage } from './pagination.js';
import { slugify } from '../venues/venues.service.js';

describe('cursor pagination', () => {
  it('round-trips a cursor', () => {
    const c = { v: '2026-12-06T00:00:00.000Z', id: 'abc' };
    expect(decodeCursor(encodeCursor(c))).toEqual(c);
  });

  it('rejects a tampered cursor', () => {
    expect(() => decodeCursor('not-a-cursor')).toThrow(BadRequestException);
  });

  it('trims the extra row and returns a next cursor', () => {
    const rows = [{ id: 'a' }, { id: 'b' }, { id: 'c' }];
    const page = toPage(rows, 2, (r) => r.id);
    expect(page.items.map((r) => r.id)).toEqual(['a', 'b']);
    expect(decodeCursor(page.nextCursor!)).toEqual({ v: 'b', id: 'b' });
    expect(toPage(rows, 3, (r) => r.id).nextCursor).toBeNull();
  });
});

describe('slugify', () => {
  it('strips accents and symbols', () => {
    expect(slugify('Mi Bar Ñandú & Co.')).toBe('mi-bar-nandu-co');
  });
});
