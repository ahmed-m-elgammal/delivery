// Admin live board, read-only. Open orders sit in one column per status step,
// oldest first, so the order that has waited longest is at the top of its
// column. Age is the one number a reader can compare across cards and the one
// position can honestly follow; lateness is excess over a per-vendor limit, so
// it marks a card in colour instead of moving it. The steps come from the status config (AGENTS.md rule 6): a column
// is a step that is not final, and the screen keeps no list of codes.
//
// The elapsed time on each card is derived on the screen from placedAt, never
// fetched (docs/dashboard-realtime.md rule 4).
import type { AdminOrderRow, OrderStatusStep } from '../../admin-orders/domain/orders';

export interface BoardColumn {
  step: OrderStatusStep;
  rows: AdminOrderRow[];
}

export interface BoardLayout {
  columns: BoardColumn[];
  /** Open orders whose status is not one of the board's steps. Shown, never dropped. */
  unplaced: AdminOrderRow[];
}

const oldestFirst = (a: AdminOrderRow, b: AdminOrderRow) =>
  a.placedAt < b.placedAt ? -1 : a.placedAt > b.placedAt ? 1 : a.id < b.id ? -1 : 1;

/** The worst late part per order code, as the stuck screen measured it. */
export type LateByCode = ReadonlyMap<string, { overMin: number }>;

export function layoutBoard(steps: OrderStatusStep[], rows: AdminOrderRow[]): BoardLayout {
  const open = steps.filter((step) => !step.isFinal);
  const finalCodes = new Set(steps.filter((step) => step.isFinal).map((step) => step.code));
  const columns = open.map((step) => ({
    step,
    rows: rows.filter((row) => row.statusCode === step.code).sort(oldestFirst),
  }));
  const known = new Set(steps.map((step) => step.code));
  const unplaced = rows
    .filter((row) => !known.has(row.statusCode) && !finalCodes.has(row.statusCode))
    .sort(oldestFirst);
  return { columns, unplaced };
}

/** Applies one live change: a final status leaves the board, anything else replaces or adds. */
export function applyUpsert(
  rows: AdminOrderRow[],
  row: AdminOrderRow,
  steps: OrderStatusStep[],
): AdminOrderRow[] {
  const rest = rows.filter((existing) => existing.id !== row.id);
  const isFinal = steps.some((step) => step.code === row.statusCode && step.isFinal);
  return isFinal ? rest : [...rest, row];
}

export type BoardConnection = 'connecting' | 'live' | 'offline';

export interface BoardHandlers {
  onConnectionChange: (state: BoardConnection) => void;
  onSnapshot: (rows: AdminOrderRow[]) => void;
  onUpsert: (row: AdminOrderRow) => void;
}
