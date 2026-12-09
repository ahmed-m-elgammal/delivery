// The delivery fee formula, written a second time so the server's number can be
// checked against something that is not the server.
//
// It mirrors calc_delivery_fee in supabase/migrations/0013_fee_engine.sql:
// the first vendor pays the flat base (or the base plus the per-km rate on its
// distance), every added vendor adds extra_vendor_fee_pct of the base, the
// compounding formula multiplies instead of adding, the vendor gap and the
// out-of-range legs add on top, and the total is rounded once at the end.
//
// Every input comes from the settings rows and from the legs the server itself
// returned with the quote, so nothing here is a guess about the project.

export interface FeeSettings {
  mode: string;
  base: number;
  rate: number;
  factor: number;
  /** extra_vendor_fee_pct, as a percentage. */
  pct: number;
  formula: string;
  gapKm: number;
  rounding: string;
  rangeKm: number | null;
  outRate: number;
  outRule: string;
}

export interface Leg {
  distance_km: number | string;
  gap_km: number | string | null;
}

const num = (value: unknown): number => (value === null || value === undefined ? 0 : Number(value));

/** Postgres round(numeric) on a positive value: nearest, half away from zero. */
const roundHalfUp = (value: number): number => Math.round(value);

/**
 * floor/ceil of a value that came out of floating point arithmetic. A product
 * that is exactly 3906 on the server can land at 3905.9999999999995 here, and
 * that is a difference of representation, not of money.
 */
const roundFee = (value: number, rounding: string): number =>
  rounding === 'up' ? Math.ceil(value - 1e-7) : Math.floor(value + 1e-7);

export function expectedDeliveryFee(legs: Leg[], settings: FeeSettings, formula = settings.formula): number {
  const n = legs.length;
  if (n === 0) throw new Error('a cart needs at least one leg');
  const first = num(legs[0].distance_km) * settings.factor;
  const base = settings.base;
  const firstFee = settings.mode === 'per_distance' ? Math.max(base, base + settings.rate * first) : base;

  let steps = 0;
  let gapExtra = 0;
  for (let i = 1; i < n; i += 1) {
    steps += (base * settings.pct) / 100;
    if (settings.mode === 'per_distance') {
      const gap = num(legs[i].gap_km) * settings.factor;
      if (gap > settings.gapKm) gapExtra += settings.rate * gap;
    }
  }

  let fee = formula === 'compounding'
    ? firstFee * Math.pow(1 + settings.pct / 100, n - 1) + gapExtra
    : firstFee + steps + gapExtra;

  if (settings.rangeKm !== null) {
    let outCount = 0;
    let rangeExtra = 0;
    for (const leg of legs) {
      const km = num(leg.distance_km) * settings.factor;
      if (km > settings.rangeKm) {
        outCount += 1;
        if (settings.outRule === 'per_distance') rangeExtra += settings.outRate * (km - settings.rangeKm);
      }
    }
    fee = settings.outRule === 'double' && outCount > 0 ? fee * 2 : fee + rangeExtra;
  }

  return roundFee(fee, settings.rounding);
}

/** The commission the platform keeps from a delivery fee (calc_commission). */
export const commissionOf = (fee: number, pct: number): number => roundHalfUp((fee * pct) / 100);
