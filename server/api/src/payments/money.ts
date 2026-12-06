// Prices are stored as numeric(12,2) decimal strings in major units. All
// arithmetic happens on integer hundredths to avoid floating-point drift.

/** Currencies Stripe charges in whole units (no minor unit). */
const ZERO_DECIMAL = new Set([
  'BIF',
  'CLP',
  'DJF',
  'GNF',
  'JPY',
  'KMF',
  'KRW',
  'MGA',
  'PYG',
  'RWF',
  'UGX',
  'VND',
  'VUV',
  'XAF',
  'XOF',
  'XPF',
]);

export const isZeroDecimal = (currency: string) =>
  ZERO_DECIMAL.has(currency.toUpperCase());

/** "50000.5" -> 5000050 */
export function toHundredths(decimal: string | number): number {
  const s = typeof decimal === 'number' ? decimal.toFixed(2) : decimal.trim();
  const m = /^(\d+)(?:\.(\d{1,2}))?$/.exec(s);
  if (!m) throw new Error(`Invalid amount: ${decimal}`);
  return Number(m[1]) * 100 + Number((m[2] ?? '').padEnd(2, '0'));
}

/** 5000050 -> "50000.50" */
export function fromHundredths(h: number): string {
  return `${Math.trunc(h / 100)}.${String(h % 100).padStart(2, '0')}`;
}

/** Amount in the smallest unit Stripe expects for the currency. */
export function toStripeAmount(hundredths: number, currency: string): number {
  return isZeroDecimal(currency) ? Math.round(hundredths / 100) : hundredths;
}

/**
 * Platform fee on a subtotal, rounded to what the currency can express
 * (whole units for zero-decimal currencies).
 */
export function platformFee(
  subtotalHundredths: number,
  percent: number,
  currency: string,
): number {
  if (subtotalHundredths === 0 || percent === 0) return 0;
  const raw = (subtotalHundredths * percent) / 100;
  return isZeroDecimal(currency)
    ? Math.round(raw / 100) * 100
    : Math.round(raw);
}
