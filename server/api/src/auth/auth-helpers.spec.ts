import { ageOn } from './age.js';
import { hashPassword, verifyPassword } from './password.js';

describe('ageOn', () => {
  const now = new Date('2026-12-06T12:00:00Z');
  it('counts whole years', () => {
    expect(ageOn('2008-12-06', now)).toBe(18);
    expect(ageOn('2008-12-07', now)).toBe(17);
    expect(ageOn('1990-01-01', now)).toBe(36);
  });
});

describe('password hashing', () => {
  it('verifies the right password and rejects others', async () => {
    const hash = await hashPassword('correct horse battery');
    expect(hash.startsWith('scrypt$')).toBe(true);
    expect(await verifyPassword('correct horse battery', hash)).toBe(true);
    expect(await verifyPassword('wrong', hash)).toBe(false);
    expect(await verifyPassword('x', 'garbage')).toBe(false);
  });
});
