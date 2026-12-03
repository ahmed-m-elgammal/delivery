// Payouts screen data.
//
// The vendor account is the cash ledger in schema-v1 section 7: the vendor is
// owed the food total of each order part, and Marketak takes no commission out
// of that (rules-v1 3.1: the platform's income is a share of the delivery fee).
// Corrections arrive as adjustments and a settlement is money that has already
// gone out. The balance is what Marketak still owes the vendor, so it is the sum
// of every row minus every settlement. All amounts are integer piasters.
//
// Pickup parts and own-rider parts write no ledger entries, so they never show up
// here; the screen says that in plain words instead of leaving a gap.

/** One settled order: the food total the vendor is owed. */
export interface StatementRow {
  id: string;
  /** Order code as the vendor reads it to support. Stays Latin in both languages. */
  orderCode: string;
  /** ISO day the order was delivered and counted. */
  at: string;
  foodPiasters: number;
}

/** A correction on the account, positive or negative, with the reason. */
export interface Adjustment {
  id: string;
  at: string;
  amountPiasters: number;
  /** i18n key of the plain-language reason. */
  noteKey: string;
  /** The order it belongs to, when it belongs to one. */
  orderCode?: string;
}

/** Money already sent to the vendor. */
export interface Settlement {
  id: string;
  settledAt: string;
  amountPiasters: number;
}

export interface AccountTotals {
  foodPiasters: number;
  adjustmentPiasters: number;
  settledPiasters: number;
  balancePiasters: number;
}

/** How many statement rows one page holds, matching the paged reads elsewhere. */
export const STATEMENT_PAGE_SIZE = 5;

export const STATEMENT_ROWS: StatementRow[] = [
  { id: 'row-1043', orderCode: 'MK-1043', at: '2026-12-03', foodPiasters: 24000 },
  { id: 'row-1041', orderCode: 'MK-1041', at: '2026-12-03', foodPiasters: 18500 },
  { id: 'row-1038', orderCode: 'MK-1038', at: '2026-12-02', foodPiasters: 31000 },
  { id: 'row-1035', orderCode: 'MK-1035', at: '2026-12-02', foodPiasters: 12750 },
  { id: 'row-1031', orderCode: 'MK-1031', at: '2026-12-01', foodPiasters: 45000 },
  { id: 'row-1028', orderCode: 'MK-1028', at: '2026-12-01', foodPiasters: 9200 },
  { id: 'row-1024', orderCode: 'MK-1024', at: '2026-11-30', foodPiasters: 27600 },
];

export const ADJUSTMENTS: Adjustment[] = [
  {
    id: 'adj-1',
    at: '2026-12-01',
    amountPiasters: -2500,
    noteKey: 'payouts.adjustmentRefusal',
    orderCode: 'MK-1019',
  },
];

export const SETTLEMENTS: Settlement[] = [
  { id: 'set-2', settledAt: '2026-11-28', amountPiasters: 45000 },
  { id: 'set-1', settledAt: '2026-11-21', amountPiasters: 38000 },
];

const sum = (values: number[]) => values.reduce((total, value) => total + value, 0);

export function accountTotals(
  rows: StatementRow[],
  adjustments: Adjustment[],
  settlements: Settlement[],
): AccountTotals {
  const foodPiasters = sum(rows.map((row) => row.foodPiasters));
  const adjustmentPiasters = sum(adjustments.map((adjustment) => adjustment.amountPiasters));
  const settledPiasters = sum(settlements.map((settlement) => settlement.amountPiasters));
  return {
    foodPiasters,
    adjustmentPiasters,
    settledPiasters,
    balancePiasters: foodPiasters + adjustmentPiasters - settledPiasters,
  };
}
