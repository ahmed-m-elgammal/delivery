// The promo screen's numbers and its two lists. Pure, so the totals are tested
// without a browser: the tiles, the tabs and the tables all read from here.
import type { Promo, VendorPromo } from '../domain/promos.ts';

export type PromoTab = 'platform' | 'vendor';

export const PROMO_TABS: PromoTab[] = ['platform', 'vendor'];

/** Every use of every platform code, which is what the code took off in total. */
export function usesTotal(promos: Promo[]): number {
  return promos.reduce((sum, promo) => sum + promo.uses, 0);
}

/** Piasters the platform's codes have taken off so far. */
export function givenTotal(promos: Promo[]): number {
  return promos.reduce((sum, promo) => sum + promo.discountGiven, 0);
}

/** Vendor codes still waiting on a decision: the only ones the screen asks for. */
export function waitingVendors(codes: VendorPromo[]): number {
  return codes.filter((code) => code.status === 'pending').length;
}
