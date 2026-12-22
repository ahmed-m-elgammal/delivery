// Payouts screen data, read from the vendor's own cash ledger (migration 0059,
// vendor_payouts). The vendor is owed the food total of each counted order part;
// Marketak takes no commission from it (rules-v1 3.1). A refused order still
// owes him its food (0024) and arrives as its own entry, so it is counted on its
// own line and never hidden inside the orders. Corrections arrive as adjustments
// and a settlement is money that already went out. The server adds the totals up,
// so they always cover every row, not only the rows on screen.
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
  /** A refused order Marketak paid him for anyway (0024), not one he sold. */
  refused: boolean;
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

/** Money already sent to the vendor, positive: what he received. */
export interface Settlement {
  id: string;
  settledAt: string;
  amountPiasters: number;
}

export interface AccountTotals {
  /** The food of the orders that were delivered. */
  foodPiasters: number;
  /** The food of refused orders Marketak paid for anyway. */
  refusalPiasters: number;
  adjustmentPiasters: number;
  settledPiasters: number;
  balancePiasters: number;
}

export interface PayoutsPage {
  totals: AccountTotals;
  rows: StatementRow[];
  adjustments: Adjustment[];
  settlements: Settlement[];
  /**
   * The last payout that went out, whatever page of the ledger it sits on, or
   * null when none has. The page's own rows cannot answer this: a busy day can
   * fill it with orders and push the payout off the bottom.
   */
  lastSettlement: Settlement | null;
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
  refusals?: number | string;
  adjustments?: number | string;
  settled?: number | string;
  balance?: number | string;
  /** {at, amount} of the last payout, or null when none has gone out. */
  last_settlement?: { at?: string; amount?: number | string } | null;
  rows?: PayoutEntryRow[];
}

const whole = (value: number | string | null | undefined): number => {
  const n = Number(value ?? 0);
  return Number.isFinite(n) ? Math.round(n) : 0;
};

const day = (iso: string) => iso.slice(0, 10);

export function parsePayouts(body: PayoutsBody): PayoutsPage {
  const entries = body.rows ?? [];
  const last = entries[entries.length - 1];
  const lastSettlement = body.last_settlement?.at
    ? {
        id: 'last',
        settledAt: day(body.last_settlement.at),
        // the server sends what went out, positive
        amountPiasters: whole(body.last_settlement.amount),
      }
    : null;
  return {
    totals: {
      foodPiasters: whole(body.food),
      refusalPiasters: whole(body.refusals),
      adjustmentPiasters: whole(body.adjustments),
      settledPiasters: whole(body.settled),
      balancePiasters: whole(body.balance),
    },
    rows: entries
      .filter((e) => e.entry_type === 'vendor_food_due' || e.entry_type === 'refusal_food_due')
      .map((e) => ({
        id: String(e.id),
        orderCode: e.order_code ?? '',
        at: day(e.created_at),
        foodPiasters: whole(e.amount),
        refused: e.entry_type === 'refusal_food_due',
      })),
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
      // the ledger writes a payout as a negative entry; what he received is positive
      .map((e) => ({ id: String(e.id), settledAt: day(e.created_at), amountPiasters: -whole(e.amount) })),
    lastSettlement,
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
    lastSettlement: current.lastSettlement,
    cursor: older.cursor ?? current.cursor,
    entryCount: older.entryCount,
  };
}
