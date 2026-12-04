import type { OverviewOrder, OverviewOrderStatus } from '../domain/overview';

/** The day the demo data is "today". */
export const DEMO_TODAY = '2026-12-04';

/** Stands in for the commission_pct setting (rules-v1 Q12 default). */
export const DEMO_COMMISSION_PCT = 25;

type Row = [
  day: string,
  status: OverviewOrderStatus,
  items: number,
  fee: number,
  fulfilment?: 'delivery' | 'pickup',
  mode?: 'platform_riders' | 'own_riders',
];

const ROWS: Row[] = [
  ['2026-12-04', 'delivered', 24000, 2500],
  ['2026-12-04', 'delivered', 18500, 3000],
  ['2026-12-04', 'delivered', 31000, 0, 'pickup'],
  ['2026-12-04', 'open', 12750, 2500],
  ['2026-12-04', 'open', 45000, 3750],
  ['2026-12-04', 'cancelled', 9200, 2500],
  ['2026-12-03', 'delivered', 27600, 2500],
  ['2026-12-03', 'delivered', 21000, 3000, 'delivery', 'own_riders'],
  ['2026-12-03', 'delivered', 15500, 2500],
  ['2026-12-03', 'refused', 19800, 3000],
  ['2026-12-02', 'delivered', 33000, 3750],
  ['2026-12-02', 'delivered', 14250, 2500],
  ['2026-12-01', 'delivered', 28000, 2500],
  ['2026-12-01', 'delivered', 17000, 3000],
  ['2026-12-01', 'delivered', 22500, 2500],
  ['2026-11-30', 'delivered', 26000, 2500],
  ['2026-11-30', 'cancelled', 8000, 2500],
  ['2026-11-29', 'delivered', 19000, 3000],
];

export const DEMO_ORDERS: OverviewOrder[] = ROWS.map(
  ([day, status, itemsPiasters, deliveryFeePiasters, fulfilment, deliveryMode], index) => ({
    id: `demo-${index + 1}`,
    day,
    status,
    itemsPiasters,
    deliveryFeePiasters,
    fulfilment: fulfilment ?? 'delivery',
    deliveryMode: deliveryMode ?? 'platform_riders',
  }),
);
