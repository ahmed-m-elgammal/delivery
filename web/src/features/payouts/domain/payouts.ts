// Payouts screen data, read from the vendor's own cash ledger (migration 0059,
// vendor_payouts). The vendor is owed the food total of each counted order part;
// Marketak takes no commission from it (rules-v1 3.1). Corrections arrive as
// adjustments and a settlement is money that already went out. The server adds
// the totals up, so they always cover every row, not only the rows on screen.
// All amounts are integer piasters.
//
// Pickup parts and own-rider parts write no ledger entries, so they never show up
// here; the screen says that in plain words instead of leaving a gap.

/** One counted order: the food total the vendor is owed. */
export interface StatementRow {
  id: string;
  /** Order code as the vendor reads it to support. Stays Latin in both languages. */
  orderCode: string;
  /** ISO day the entry was written. */
  at: string;
  foodPiasters: number;
}

/** A correction on the account, positive or negative. */
export interface Adjustment {
  id: string;
  at: string;
  amountPiasters: number;
  /** The reason the admin typed, or empty. */
  note: string;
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

export interface PayoutsPage {
  totals: AccountTotals;
  rows: StatementRow[];
  adjustments: Adjustment[];
  settlements: Settlement[];
  /** Ledger id of the oldest entry read, to ask for the next page. */
  cursor: number | null;
  /** How many ledger entries the page held, so the screen knows when it is full. */
  entryCount: number;
}

/** How many ledger entries one read holds. */
export const PAYOUTS_PAGE_SIZE = 20;

export interface PayoutEntryRow {
  id: number | string;
  entry_type: string;
  amount: number | string;
  note: string | null;
  created_at: string;
  order_code: string | null;
}

export interface PayoutsBody {
  food?: number | string;
  adjustments?: number | string;
  settled?: number | string;
  balance?: number | string;
  rows?: PayoutEntryRow[];
}

const whole = (value: number | string | null | undefined): number => {
  const n = Number(value ?? 0);
  return Number.isFinite(n) ? Math.round(n) : 0;
};

export function parsePayouts(body: PayoutsBody): PayoutsPage {
  const entries = body.rows ?? [];
  const day = (iso: string) => iso.slice(0, 10);
  const last = entries[entries.length - 1];
  return {
    totals: {
      foodPiasters: whole(body.food),
      adjustmentPiasters: whole(body.adjustments),
      settledPiasters: whole(body.settled),
      balancePiasters: whole(body.balance),
    },
    rows: entries
      .filter((e) => e.entry_type === 'vendor_food_due' || e.entry_type === 'refusal_food_due')
      .map((e) => ({ id: String(e.id), orderCode: e.order_code ?? '', at: day(e.created_at), foodPiasters: whole(e.amount) })),
    adjustments: entries
      .filter((e) => e.entry_type === 'adjustment')
      .map((e) => ({
        id: String(e.id),
        at: day(e.created_at),
        amountPiasters: whole(e.amount),
        note: (e.note ?? '').trim(),
        orderCode: e.order_code ?? undefined,
      })),
    settlements: entries
      .filter((e) => e.entry_type === 'settlement')
      .map((e) => ({ id: String(e.id), settledAt: day(e.created_at), amountPiasters: -whole(e.amount) })),
    cursor: last ? Number(last.id) : null,
    entryCount: entries.length,
  };
}

/** Joins an older page onto what is on screen. Totals come from the newest read. */
export function appendPage(current: PayoutsPage, older: PayoutsPage): PayoutsPage {
  return {
    totals: current.totals,
    rows: [...current.rows, ...older.rows],
    adjustments: [...current.adjustments, ...older.adjustments],
    settlements: [...current.settlements, ...older.settlements],
    cursor: older.cursor ?? current.cursor,
    entryCount: older.entryCount,
  };
}
