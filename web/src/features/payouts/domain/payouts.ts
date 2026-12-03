// Payouts screen data.
//
// The vendor account is the cash ledger in schema-v1 section 7: the vendor is
// owed the food total of each order part, the platform commission comes off it,
// corrections arrive as adjustments, and a settlement is money that has already
// gone out. The balance is what Marketak still owes the vendor, so it is the sum
// of every row minus every settlement. All amounts are integer piasters.
//
// Pickup parts and own-rider parts write no ledger entries, so they never show up
// here; the screen says that in plain words instead of leaving a gap.

/** One settled order: what the vendor earned and what the platform took. */
export interface StatementRow {
  id: string;
  /** Order code as the vendor reads it to support. Stays Latin in both languages. */
  orderCode: string;
  /** ISO day the order was delivered and counted. */
  at: string;
  foodPiasters: number;
  commissionPiasters: number;
}

/** A correction on the account, positive or negative, with the reason. */
export interface Adjustment {
  id: string;
  at: string;
  amountPiasters: number;
  /** i18n key of the plain-language reason. */
  noteKey: string;
}

/** Money already sent to the vendor. */
export interface Settlement {
  id: string;
  settledAt: string;
  amountPiasters: number;
}

export interface AccountTotals {
  foodPiasters: number;
  commissionPiasters: number;
  adjustmentPiasters: number;
  settledPiasters: number;
  balancePiasters: number;
}

/** How many statement rows one page holds, matching the paged reads elsewhere. */
export const STATEMENT_PAGE_SIZE = 5;

export const STATEMENT_ROWS: StatementRow[] = [
  { id: 'row-1043', orderCode: 'MK-1043', at: '2026-12-03', foodPiasters: 24000, commissionPiasters: 6000 },
  { id: 'row-1041', orderCode: 'MK-1041', at: '2026-12-03', foodPiasters: 18500, commissionPiasters: 4625 },
  { id: 'row-1038', orderCode: 'MK-1038', at: '2026-12-02', foodPiasters: 31000, commissionPiasters: 7750 },
  { id: 'row-1035', orderCode: 'MK-1035', at: '2026-12-02', foodPiasters: 12750, commissionPiasters: 3188 },
  { id: 'row-1031', orderCode: 'MK-1031', at: '2026-12-01', foodPiasters: 45000, commissionPiasters: 11250 },
  { id: 'row-1028', orderCode: 'MK-1028', at: '2026-12-01', foodPiasters: 9200, commissionPiasters: 2300 },
  { id: 'row-1024', orderCode: 'MK-1024', at: '2026-11-30', foodPiasters: 27600, commissionPiasters: 6900 },
];

export const ADJUSTMENTS: Adjustment[] = [
  {
    id: 'adj-1',
    at: '2026-12-01',
    amountPiasters: -2500,
    noteKey: 'payouts.adjustmentRefund',
  },
];

export const SETTLEMENTS: Settlement[] = [
  { id: 'set-2', settledAt: '2026-11-28', amountPiasters: 45000 },
  { id: 'set-1', settledAt: '2026-11-21', amountPiasters: 38000 },
];

const sum = (values: number[]) => values.reduce((total, value) => total + value, 0);

export function netPiasters(row: StatementRow): number {
  return row.foodPiasters - row.commissionPiasters;
}

export function accountTotals(
  rows: StatementRow[],
  adjustments: Adjustment[],
  settlements: Settlement[],
): AccountTotals {
  const foodPiasters = sum(rows.map((row) => row.foodPiasters));
  const commissionPiasters = sum(rows.map((row) => row.commissionPiasters));
  const adjustmentPiasters = sum(adjustments.map((adjustment) => adjustment.amountPiasters));
  const settledPiasters = sum(settlements.map((settlement) => settlement.amountPiasters));
  return {
    foodPiasters,
    commissionPiasters,
    adjustmentPiasters,
    settledPiasters,
    balancePiasters:
      foodPiasters - commissionPiasters + adjustmentPiasters - settledPiasters,
  };
}
