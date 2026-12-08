// The demo build's promos, so a build with no Supabase config still shows every
// state the screen can draw. The live build reads vendor_promos_list (0141) and
// never touches this file: `promosRepository` in ./index.ts picks the source.
import type { Promo } from '../domain/promos';

export const PROMOS: Promo[] = [
  {
    id: 'pr-1',
    code: 'WELCOME20',
    kind: 'percent',
    value: 20,
    status: 'active',
    approvedBy: 'Marketak',
    startsAt: '2026-12-01',
    expiresAt: '2027-01-31',
    redemptions: 148,
  },
  {
    id: 'pr-2',
    code: 'FREEDEL',
    kind: 'delivery',
    value: 2500,
    status: 'active',
    approvedBy: 'Marketak',
    startsAt: '2026-11-01',
    expiresAt: null,
    redemptions: 62,
  },
  {
    id: 'pr-3',
    code: 'GRILL10',
    kind: 'percent',
    value: 10,
    status: 'pending',
    approvedBy: null,
    startsAt: '2026-12-05',
    expiresAt: '2026-12-20',
    redemptions: 0,
  },
  {
    id: 'pr-4',
    code: 'EID25',
    kind: 'fixed',
    value: 2550,
    status: 'draft',
    approvedBy: null,
    startsAt: '2027-03-01',
    expiresAt: '2027-03-10',
    redemptions: 0,
  },
  {
    id: 'pr-5',
    code: 'RAMADAN',
    kind: 'fixed',
    value: 5000,
    status: 'expired',
    approvedBy: 'Marketak',
    startsAt: '2026-03-01',
    expiresAt: '2026-04-10',
    redemptions: 210,
  },
];
