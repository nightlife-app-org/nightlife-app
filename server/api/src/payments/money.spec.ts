import {
  fromHundredths,
  platformFee,
  toHundredths,
  toStripeAmount,
} from './money.js';

describe('money', () => {
  it('parses and formats decimal strings exactly', () => {
    expect(toHundredths('50000.00')).toBe(5_000_000);
    expect(toHundredths('19.9')).toBe(1990);
    expect(toHundredths(0.1 + 0.2)).toBe(30);
    expect(fromHundredths(1990)).toBe('19.90');
    expect(fromHundredths(5)).toBe('0.05');
    expect(() => toHundredths('-1')).toThrow();
  });

  it('converts to Stripe units per currency', () => {
    expect(toStripeAmount(1990, 'usd')).toBe(1990);
    expect(toStripeAmount(5_000_000, 'PYG')).toBe(50_000);
  });

  it('rounds the platform fee to what the currency can express', () => {
    expect(platformFee(1999, 5, 'USD')).toBe(100); // 99.95 -> 100 cents
    expect(platformFee(5_000_000, 5, 'PYG')).toBe(250_000); // 2,500 PYG
    expect(platformFee(3_333_300, 5, 'PYG')).toBe(166_700); // 1,666.65 -> 1,667
    expect(platformFee(0, 5, 'USD')).toBe(0);
  });
});
