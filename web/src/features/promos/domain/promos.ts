// The branch's offers: the codes a vendor runs, how much each takes off, and
// whether it is live. These are promo rows; the fixture below is what the review
// build reads until the promo API is wired.

export type PromoKind = 'percent' | 'fixed';

export interface Promo {
  id: string;
  /** The code a customer types, kept in Latin letters like the menu prints it. */
  code: string;
  kind: PromoKind;
  /** Percent when kind is 'percent', piasters when kind is 'fixed'. */
  value: number;
  /** Smallest order the code applies to, in piasters. Zero means no minimum. */
  minOrderPiasters: number;
  active: boolean;
  /** ISO date the code stops working, or null when it runs until stopped. */
  endsAt: string | null;
  /** How many orders used the code so far. */
  redemptions: number;
}

export const PROMOS: Promo[] = [
  {
    id: 'pr-1',
    code: 'WELCOME20',
    kind: 'percent',
    value: 20,
    minOrderPiasters: 10000,
    active: true,
    endsAt: '2027-01-31',
    redemptions: 148,
  },
  {
    id: 'pr-2',
    code: 'FREEDEL',
    kind: 'fixed',
    value: 2500,
    minOrderPiasters: 15000,
    active: true,
    endsAt: null,
    redemptions: 62,
  },
  {
    id: 'pr-3',
    code: 'GRILL10',
    kind: 'percent',
    value: 10,
    minOrderPiasters: 0,
    active: false,
    endsAt: '2026-12-20',
    redemptions: 34,
  },
  {
    id: 'pr-4',
    code: 'RAMADAN',
    kind: 'fixed',
    value: 5000,
    minOrderPiasters: 25000,
    active: false,
    endsAt: '2026-04-10',
    redemptions: 210,
  },
];

/** How many codes are live right now. */
export function activeCount(promos: Promo[]): number {
  return promos.filter((promo) => promo.active).length;
}
